import 'package:flutter/material.dart';
import 'package:nitro_fold_duo_flutter_ui/nitro_fold_duo_flutter_ui.dart';

import '../widgets/horizontal_chrome.dart';

/// Pushed page — exercises the back control in the vertical bar.
class DetailPage extends StatelessWidget {
  const DetailPage({super.key});

  @override
  Widget build(BuildContext context) {
    void pop() => Navigator.of(context).pop();

    return Scaffold(
      body: DuoBarScaffold(
        title: const Text(
          'Detail',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        leading: DuoBarItem(
          symbol: 'chevron.backward',
          title: 'Back',
          onPressed: pop,
        ),
        horizontalChrome: (context, body) =>
            HorizontalChrome(title: 'Detail', onBack: pop, body: body),
        // In one pane rather than centred on the whole body, where the message
        // would sit across the crease whenever the fold divides the display.
        body: const DuoSplit(
          key: Key('detailBody'),
          primary: Center(child: Text('Pushed page — use the back control')),
          secondary: SizedBox.shrink(),
        ),
      ),
    );
  }
}
