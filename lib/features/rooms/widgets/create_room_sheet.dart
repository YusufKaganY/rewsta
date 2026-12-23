import 'package:material_ui/material_ui.dart';

import 'package:rewsta/features/rooms/validators.dart';

// Oda açma formunun sonucu. Spoilersız odada sezon ve bölüm null.
typedef NewRoomInput = ({String title, int? season, int? episode});

// Oda açma formunu alt sayfa olarak açar. Kullanıcı vazgeçerse null döner.
// Form yalnızca veriyi toplar; kaydetmeyi çağıran yapar (içerik henüz
// contents'te yoksa önce onu eklemek gerekir).
Future<NewRoomInput?> showCreateRoomSheet(
  BuildContext context, {
  required bool isMovie,
  required Map<int, int> seasonEpisodeCounts,
}) {
  return showModalBottomSheet<NewRoomInput>(
    context: context,
    isScrollControlled: true, // klavye açılınca form yukarı itilsin
    showDragHandle: true,
    builder: (_) => CreateRoomForm(
      isMovie: isMovie,
      seasonEpisodeCounts: seasonEpisodeCounts,
    ),
  );
}

class CreateRoomForm extends StatefulWidget {
  const CreateRoomForm({
    super.key,
    required this.isMovie,
    required this.seasonEpisodeCounts,
  });

  final bool isMovie;
  // Sezon no -> bölüm sayısı. Dizide sezon/bölüm seçicisini doldurur.
  final Map<int, int> seasonEpisodeCounts;

  @override
  State<CreateRoomForm> createState() => _CreateRoomFormState();
}

class _CreateRoomFormState extends State<CreateRoomForm> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  bool _hasSpoiler = false;
  int? _season;
  int? _episode;
  String? _spoilerError;

  // Dizide sezon bilgisi yoksa seviye seçilemez; yalnızca spoilersız oda.
  bool get _canPickEpisode =>
      widget.isMovie || widget.seasonEpisodeCounts.isNotEmpty;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    final titleOk = _formKey.currentState!.validate();
    // Filmde "spoiler içerir" seviyesi sabittir (sezon 0, bölüm 1); yalnızca
    // dizide sezon ve bölüm seçilmiş mi bakılır.
    final spoilerError = widget.isMovie
        ? null
        : validateSpoilerLevel(
            hasSpoiler: _hasSpoiler,
            season: _season,
            episode: _episode,
          );
    setState(() => _spoilerError = spoilerError);
    if (!titleOk || spoilerError != null) return;

    final int? season;
    final int? episode;
    if (!_hasSpoiler) {
      season = null;
      episode = null;
    } else if (widget.isMovie) {
      season = 0;
      episode = 1;
    } else {
      season = _season;
      episode = _episode;
    }
    Navigator.of(context)
        .pop((title: _title.text.trim(), season: season, episode: episode));
  }

  @override
  Widget build(BuildContext context) {
    final seasons = widget.seasonEpisodeCounts.keys.toList()..sort();
    final episodeCount = _season == null
        ? 0
        : (widget.seasonEpisodeCounts[_season] ?? 0);

    return Padding(
      // Klavye açıkken alttaki boşluk kadar yukarı kalkar.
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Oda aç', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextFormField(
              key: const ValueKey('room-title'),
              controller: _title,
              maxLength: 60,
              decoration: const InputDecoration(labelText: 'Oda başlığı'),
              validator: validateRoomTitle,
            ),
            const SizedBox(height: 8),
            Text('Spoiler seviyesi'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Spoilersız'),
                  selected: !_hasSpoiler,
                  onSelected: (_) => setState(() => _hasSpoiler = false),
                ),
                if (_canPickEpisode)
                  ChoiceChip(
                    label: Text(
                      widget.isMovie ? 'Spoiler içerir' : 'Bölüme kadar',
                    ),
                    selected: _hasSpoiler,
                    onSelected: (_) => setState(() => _hasSpoiler = true),
                  ),
              ],
            ),
            if (!_canPickEpisode)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Bu dizinin sezon bilgisi yok; oda spoilersız açılır.',
                ),
              ),
            if (_hasSpoiler && !widget.isMovie) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      key: const ValueKey('room-season'),
                      initialValue: _season,
                      decoration: const InputDecoration(labelText: 'Sezon'),
                      items: [
                        for (final s in seasons)
                          DropdownMenuItem(value: s, child: Text('Sezon $s')),
                      ],
                      onChanged: (value) => setState(() {
                        _season = value;
                        // Sezon değişince eski bölüm geçersiz olabilir.
                        _episode = null;
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      // Sezon değişince bölüm kutusu sıfırdan kurulsun diye
                      // anahtar sezona bağlı.
                      key: ValueKey('room-episode-$_season'),
                      initialValue: _episode,
                      decoration: const InputDecoration(labelText: 'Bölüm'),
                      items: [
                        for (var e = 1; e <= episodeCount; e++)
                          DropdownMenuItem(value: e, child: Text('Bölüm $e')),
                      ],
                      onChanged: _season == null
                          ? null
                          : (value) => setState(() => _episode = value),
                    ),
                  ),
                ],
              ),
            ],
            if (_spoilerError != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  _spoilerError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _submit,
                child: const Text('Odayı aç'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
