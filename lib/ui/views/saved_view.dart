import 'package:flutter/material.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/deviation_card.dart';
import '../widgets/watch_helpers.dart';
import 'deviation_detail_view.dart';

class SavedView extends StatefulWidget {
  final AppController controller;

  const SavedView({super.key, required this.controller});

  @override
  State<SavedView> createState() => _SavedViewState();
}

class _SavedViewState extends State<SavedView> {
  bool _showApiFaves = false;

  @override
  void initState() {
    super.initState();
    if (widget.controller.isUserAuth) {
      widget.controller.loadUserFavourites();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final list = _showApiFaves && ctrl.isUserAuth
        ? ctrl.apiFavourites
        : ctrl.savedItems;

    return BezelScrollList(
      children: [
        WatchHeader(
          title: 'Favoriler',
          subtitle: '${list.length} eser',
        ),
        if (ctrl.isUserAuth) ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ChoiceChip(
                label: const Text('Yerel'),
                selected: !_showApiFaves,
                onSelected: (_) => setState(() => _showApiFaves = false),
                visualDensity: VisualDensity.compact,
                selectedColor: DaTheme.green,
                labelStyle: TextStyle(
                  fontSize: 10,
                  color: !_showApiFaves ? Colors.black : DaTheme.textPrimary,
                ),
                shape: const StadiumBorder(),
              ),
              const SizedBox(width: 6),
              ChoiceChip(
                label: const Text('Hesabım'),
                selected: _showApiFaves,
                onSelected: (_) {
                  setState(() => _showApiFaves = true);
                  ctrl.loadUserFavourites();
                },
                visualDensity: VisualDensity.compact,
                selectedColor: DaTheme.green,
                labelStyle: TextStyle(
                  fontSize: 10,
                  color: _showApiFaves ? Colors.black : DaTheme.textPrimary,
                ),
                shape: const StadiumBorder(),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (_showApiFaves && ctrl.isLoadingFavourites)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: DaTheme.green,
                ),
              ),
            ),
          )
        else if (list.isEmpty)
          const WatchEmptyState(
            icon: Icons.favorite_border_rounded,
            message: 'Henüz kaydedilen eser yok.\nKartlardaki kalp simgesine dokun.',
          )
        else
          for (final dev in list)
            DeviationCard(
              deviation: dev,
              isSaved: ctrl.isSavedLocally(dev.deviationId),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => DeviationDetailView(
                    controller: ctrl,
                    deviation: dev,
                  ),
                ),
              ),
              onSaveTap: () => ctrl.toggleSaveOrFave(dev),
            ),
      ],
    );
  }
}
