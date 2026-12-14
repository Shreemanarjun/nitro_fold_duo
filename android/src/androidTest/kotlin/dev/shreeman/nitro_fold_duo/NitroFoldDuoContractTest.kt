package dev.shreeman.nitro_fold_duo

import android.app.Activity
import android.hardware.Sensor
import android.hardware.SensorManager
import android.widget.FrameLayout
import androidx.test.ext.junit.rules.ActivityScenarioRule
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.window.layout.FoldingFeature
import androidx.window.layout.FoldingFeature.OcclusionType
import androidx.window.layout.FoldingFeature.Orientation
import androidx.window.layout.FoldingFeature.State
import androidx.window.testing.layout.FoldingFeature
import androidx.window.testing.layout.TestWindowLayoutInfo
import androidx.window.testing.layout.WindowLayoutInfoPublisherRule
import io.flutter.embedding.android.FlutterView
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withTimeout
import nitro.nitro_fold_duo_module.DuoHingeStatus
import nitro.nitro_fold_duo_module.DuoInsets
import nitro.nitro_fold_duo_module.DuoRegionKind
import nitro.nitro_fold_duo_module.DuoReservedRegion
import nitro.nitro_fold_duo_module.DuoState
import nitro.nitro_fold_duo_module.DuoVerticalBarEdge
import nitro.nitro_fold_duo_module.NitroFoldDuoJniBridge
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.RuleChain
import org.junit.rules.TestRule
import org.junit.runner.RunWith

/// A bare activity to host the plugin: the contract is with WindowManager, and
/// needs no Flutter engine.
class ContractHostActivity : Activity()

/// What `NitroFoldDuoImpl` reports for each layout WindowManager can publish.
///
/// The fold is faked through `WindowLayoutInfoPublisherRule`, so every posture
/// is reachable on any emulator, foldable or not.
@RunWith(AndroidJUnit4::class)
class NitroFoldDuoContractTest {

    private val publisher = WindowLayoutInfoPublisherRule()
    private val host = ActivityScenarioRule(ContractHostActivity::class.java)

    // The publisher has to replace the tracker before the activity starts.
    @get:Rule
    val rules: TestRule = RuleChain.outerRule(publisher).around(host)

    private val impl = NitroFoldDuoImpl()

    @After
    fun detach() {
        host.scenario.onActivity {
            impl.onActivityDetached()
            NitroFoldDuoJniBridge.onActivityDetached()
        }
    }

    private fun <T> onActivity(block: (ContractHostActivity) -> T): T {
        var result: T? = null
        host.scenario.onActivity { result = block(it) }
        @Suppress("UNCHECKED_CAST")
        return result as T
    }

    private fun awaitState(what: String, matches: (DuoState) -> Boolean): DuoState =
        runBlocking {
            try {
                withTimeout(5_000) { impl.stateChanges.first(matches) }
            } catch (e: Exception) {
                throw AssertionError("$what never arrived; last state ${impl.currentState()}", e)
            }
        }

    private fun publish(vararg features: FoldingFeature) =
        publisher.overrideWindowLayoutInfo(TestWindowLayoutInfo(features.toList()))

    private fun density() = onActivity { it.resources.displayMetrics.density }

    /// The region the plugin owes for [feature], with the Flutter view at
    /// ([originX], [originY]) in the window.
    private fun expected(
        feature: FoldingFeature,
        kind: DuoRegionKind,
        isActive: Boolean,
        originX: Int = 0,
        originY: Int = 0,
    ): DuoReservedRegion {
        val density = density()
        return DuoReservedRegion(
            kind = kind,
            left = ((feature.bounds.left - originX) / density).toDouble(),
            top = ((feature.bounds.top - originY) / density).toDouble(),
            width = (feature.bounds.width() / density).toDouble(),
            height = (feature.bounds.height() / density).toDouble(),
            marginLeft = 0.0,
            marginTop = 0.0,
            marginRight = 0.0,
            marginBottom = 0.0,
            isActive = isActive,
        )
    }

    @Test
    fun reportsEveryPostureWindowManagerPublishes() {
        // Before an activity there is no window to ask about.
        assertEquals(UNAVAILABLE, impl.currentState())

        onActivity { impl.onActivityAttached(it) }

        // Attached, with nothing published yet: supported, but no fold.
        val attached = awaitState("the attached state") { it.isSupported }
        assertEquals(DuoHingeStatus.UNKNOWN, attached.hingeStatus)
        assertEquals(DuoVerticalBarEdge.UNSPECIFIED, attached.verticalBarEdge)
        assertTrue(attached.regions.isEmpty())

        data class Case(val state: State, val orientation: Orientation, val size: Int)

        val cases = listOf(
            // A flexible screen: the fold has no thickness.
            Case(State.FLAT, Orientation.VERTICAL, 0),
            Case(State.HALF_OPENED, Orientation.VERTICAL, 0),
            Case(State.HALF_OPENED, Orientation.HORIZONTAL, 0),
            Case(State.FLAT, Orientation.HORIZONTAL, 0),
            // Two panels joined by a hinge that hides what is behind it.
            Case(State.HALF_OPENED, Orientation.VERTICAL, 40),
            Case(State.FLAT, Orientation.VERTICAL, 40),
            Case(State.HALF_OPENED, Orientation.HORIZONTAL, 40),
        )

        for (case in cases) {
            val feature = onActivity {
                FoldingFeature(
                    activity = it,
                    size = case.size,
                    state = case.state,
                    orientation = case.orientation,
                )
            }
            // What WindowManager itself says about the fakes, so a change in
            // the library shows up here rather than as a confusing mismatch.
            assertEquals("$case", case.orientation, feature.orientation)
            assertEquals(
                "$case",
                if (case.size > 0) OcclusionType.FULL else OcclusionType.NONE,
                feature.occlusionType,
            )
            assertEquals(
                "$case",
                case.size > 0 || case.state == State.HALF_OPENED,
                feature.isSeparating,
            )

            publish(feature)

            val division = expected(feature, DuoRegionKind.DIVISION, feature.isSeparating)
            val regions = buildList {
                add(division)
                // An occluding hinge hides content as well as dividing it.
                if (case.size > 0) add(expected(feature, DuoRegionKind.OCCLUSION, true))
            }
            val status = when (case.state) {
                State.FLAT -> DuoHingeStatus.FULLYOPEN
                else -> DuoHingeStatus.PARTIALLYOPEN
            }
            val state = awaitState("$case") { it.regions == regions && it.hingeStatus == status }

            assertTrue("$case", state.isSupported)
            assertEquals("$case", DuoVerticalBarEdge.UNSPECIFIED, state.verticalBarEdge)
            // The band runs the full length of the window along its own axis.
            val window = onActivity { it.window.decorView.run { width to height } }
            val density = density()
            if (case.orientation == Orientation.VERTICAL) {
                assertEquals("$case", 0.0, division.top, 0.0)
                assertEquals("$case", (window.second / density).toDouble(), division.height, 0.01)
                assertEquals("$case", (case.size / density).toDouble(), division.width, 0.01)
            } else {
                assertEquals("$case", 0.0, division.left, 0.0)
                assertEquals("$case", (window.first / density).toDouble(), division.width, 0.01)
                assertEquals("$case", (case.size / density).toDouble(), division.height, 0.01)
            }
        }

        // The fold goes away — the app moved to the cover display, or into a
        // window that does not span it — and so must every region.
        publish()
        val gone = awaitState("the fold going away") { it.regions.isEmpty() }
        assertTrue(gone.isSupported)
        assertEquals(DuoHingeStatus.UNKNOWN, gone.hingeStatus)

        // Detached, the plugin knows nothing again.
        onActivity { impl.onActivityDetached() }
        assertEquals(UNAVAILABLE, impl.currentState())
    }

    @Test
    fun reportsTheHingeAngleInRadiansWhereThereIsASensor() {
        val hasSensor = onActivity {
            val manager = it.getSystemService(Activity.SENSOR_SERVICE) as SensorManager
            manager.getDefaultSensor(Sensor.TYPE_HINGE_ANGLE) != null
        }
        onActivity { impl.onActivityAttached(it) }

        if (!hasSensor) {
            assertNull(awaitState("the attached state") { it.isSupported }.hingeAngle)
            return
        }
        // The sensor reports degrees from 0 to 360; the plugin owes radians.
        val angle = awaitState("a hinge angle") { it.hingeAngle != null }.hingeAngle!!
        assertTrue("angle $angle", angle >= 0.0 && angle <= 2 * Math.PI)

        // Detaching drops the reading rather than keeping a stale one.
        onActivity { impl.onActivityDetached() }
        assertNull(impl.currentState().hingeAngle)
    }

    @Test
    fun anInstanceCreatedAfterTheActivityAttachedStillSeesIt() {
        // The order a real launch runs in: the plugin binding attaches the
        // activity, and only later does Dart ask for an instance.
        onActivity { NitroFoldDuoJniBridge.onActivityAttached(it) }
        assertFalse(impl.currentState().isSupported)

        onActivity { impl.onAttached() }
        assertTrue(awaitState("the late instance attaching") { it.isSupported }.isSupported)

        // And it is listening, not just marked supported.
        val feature = onActivity { FoldingFeature(activity = it, state = State.HALF_OPENED) }
        publish(feature)
        val state = awaitState("the fold reaching a late instance") { it.regions.isNotEmpty() }
        assertEquals(DuoHingeStatus.PARTIALLYOPEN, state.hingeStatus)
        assertEquals(
            listOf(expected(feature, DuoRegionKind.DIVISION, true)),
            state.regions,
        )

        // A second attach replaces the first rather than stacking listeners:
        // the fold is forgotten until WindowManager reports it again.
        onActivity { impl.onActivityAttached(it) }
        val reattached = awaitState("the re-attached state") { it.regions.isEmpty() }
        assertTrue(reattached.isSupported)
        assertEquals(DuoHingeStatus.UNKNOWN, reattached.hingeStatus)
        publish(feature)
        awaitState("the fold after re-attaching") { it.regions.size == 1 }

        // With no activity attached anywhere, a new instance stays unavailable.
        onActivity { NitroFoldDuoJniBridge.onActivityDetached() }
        val orphan = NitroFoldDuoImpl().also { it.onAttached() }
        assertEquals(UNAVAILABLE, orphan.currentState())
    }

    @Test
    fun regionsAreInTheFlutterViewsCoordinatesNotTheWindows() {
        // An add-to-app host that places the Flutter view away from the
        // window's origin.
        val view = onActivity { activity ->
            FlutterView(activity).also {
                activity.setContentView(
                    FrameLayout(activity).apply {
                        addView(
                            it,
                            FrameLayout.LayoutParams(
                                FrameLayout.LayoutParams.MATCH_PARENT,
                                FrameLayout.LayoutParams.MATCH_PARENT,
                            ).apply {
                                leftMargin = 40
                                topMargin = 100
                            },
                        )
                    },
                )
            }
        }
        fun origin() = onActivity { IntArray(2).also(view::getLocationInWindow) }

        onActivity { impl.onActivityAttached(it) }
        val feature = onActivity {
            FoldingFeature(activity = it, state = State.HALF_OPENED, orientation = Orientation.VERTICAL)
        }
        publish(feature)

        // Wherever the system put the content area, the view is at least its
        // own margins in, and the region is offset by exactly where it is.
        val first = origin()
        assertTrue("origin ${first.toList()}", first[0] >= 40 && first[1] >= 100)
        val shifted = expected(feature, DuoRegionKind.DIVISION, true, first[0], first[1])
        awaitState("the region in view coordinates") { it.regions == listOf(shifted) }
        assertEquals(
            (feature.bounds.left - first[0]) / density().toDouble(),
            impl.currentState().regions.single().left,
            0.01,
        )

        // The host moves the view. No fold event follows, so the layout pass
        // has to be what republishes.
        onActivity {
            view.layoutParams = (view.layoutParams as FrameLayout.LayoutParams).apply {
                leftMargin = 0
                topMargin = 0
            }
        }
        val second = origin()
        assertEquals(first[0] - 40, second[0])
        assertEquals(first[1] - 100, second[1])
        val moved = expected(feature, DuoRegionKind.DIVISION, true, second[0], second[1])
        awaitState("the region following the view") { it.regions == listOf(moved) }
    }

    @Test
    fun barCallsAreAcceptedAndIgnored() {
        onActivity { impl.onActivityAttached(it) }
        val before = awaitState("the attached state") { it.isSupported }

        // The Liquid Glass bar is an iPhone Duo control. Every call has to be
        // safe to make on Android, with any arguments.
        impl.updateGlassCapsule(1, listOf("bookmark", "tag"), listOf("Bookmark", ""), 0, 0, 17.0, false)
        impl.updateGlassCapsule(-1, emptyList(), emptyList(), -1, 0xFF112233, 0.0, true)
        impl.updateGlassSurface(1, 12.0, 0, false)
        impl.updateGlassSurface(-1, 0.0, 0xFF112233, true)
        impl.setGlassCapsuleMenu(1, 0, listOf("Enhance"), listOf("wand.and.stars"))
        impl.setGlassCapsuleMenu(1, 99, emptyList(), emptyList())

        // No capsule exists, so nothing is ever pressed and the stream ends.
        assertTrue(runBlocking { withTimeout(5_000) { impl.glassCapsulePresses.toList() } }.isEmpty())
        assertEquals(before.regions, impl.currentState().regions)
        assertEquals(DuoVerticalBarEdge.UNSPECIFIED, impl.currentState().verticalBarEdge)
    }

    private companion object {
        val UNAVAILABLE = DuoState(
            isSupported = false,
            hingeStatus = DuoHingeStatus.UNKNOWN,
            verticalBarEdge = DuoVerticalBarEdge.UNSPECIFIED,
            hingeAngle = null,
            regions = emptyList(),
            cornerInsets = DuoInsets(left = 0.0, top = 0.0, right = 0.0, bottom = 0.0),
        )
    }
}
