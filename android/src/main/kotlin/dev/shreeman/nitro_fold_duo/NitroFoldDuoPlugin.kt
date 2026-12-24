package dev.shreeman.nitro_fold_duo

import android.app.Activity
import android.app.Application
import android.os.Bundle
import io.flutter.embedding.engine.plugins.FlutterPlugin
import nitro.nitro_fold_duo_module.NitroFoldDuoJniBridge

/**
 * Engine-attach entry point for Flutter and DartNative.
 *
 * Uses only the `FlutterPlugin` surface both embeddings provide. Tracks the
 * foreground activity with [Application.ActivityLifecycleCallbacks] so
 * [NitroFoldDuoImpl] can read WindowManager geometry without relying on
 * Flutter's `ActivityAware` callbacks.
 */
class NitroFoldDuoPlugin : FlutterPlugin {

    companion object {
        init { System.loadLibrary("nitro_fold_duo") }

        private var lifecycleRegistered = false
        private var resumedActivity: Activity? = null

        private fun trackActivities(application: Application) {
            if (lifecycleRegistered) return
            lifecycleRegistered = true
            application.registerActivityLifecycleCallbacks(
                object : Application.ActivityLifecycleCallbacks {
                    override fun onActivityCreated(
                        activity: Activity,
                        savedInstanceState: Bundle?,
                    ) = Unit

                    override fun onActivityStarted(activity: Activity) = Unit

                    override fun onActivityResumed(activity: Activity) {
                        resumedActivity = activity
                        NitroFoldDuoJniBridge.onActivityAttached(activity)
                    }

                    override fun onActivityPaused(activity: Activity) = Unit

                    override fun onActivityStopped(activity: Activity) = Unit

                    override fun onActivitySaveInstanceState(
                        activity: Activity,
                        outState: Bundle,
                    ) = Unit

                    override fun onActivityDestroyed(activity: Activity) {
                        if (resumedActivity === activity) {
                            resumedActivity = null
                            NitroFoldDuoJniBridge.onActivityDetached()
                        }
                    }
                },
            )
        }
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val application =
            binding.applicationContext as? Application
                ?: binding.applicationContext.applicationContext as? Application
        application?.let(::trackActivities)
        NitroFoldDuoJniBridge.registerFactory(
            { NitroFoldDuoImpl() },
            binding.applicationContext,
        )
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        // Instance cleanup runs when Dart destroys the Nitro instance
        // (impl.onDetached); the application-wide activity callbacks stay
        // registered so another engine in the same process keeps working.
    }
}
