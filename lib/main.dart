import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ── Model ──
class Note {
  final String id;
  final String title;
  final String content;
  final String category;
  final DateTime createdAt;
  final DateTime updatedAt;

  Note({
    required this.id,
    required this.title,
    required this.content,
    this.category = '默认',
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id, 'title': title, 'content': content,
        'category': category,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'], title: json['title'] ?? '', content: json['content'] ?? '',
        category: json['category'] ?? '默认',
        createdAt: DateTime.parse(json['createdAt']),
        updatedAt: DateTime.parse(json['updatedAt']),
      );
}

// ── Storage ──
class NoteStorage {
  static const _key = 'notes';
  static const _catKey = 'categories';

  static Future<List<Note>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final data = prefs.getStringList(_key) ?? [];
    return data.map((s) => Note.fromJson(json.decode(s))).toList();
  }

  static Future<void> save(List<Note> notes) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, notes.map((n) => json.encode(n.toJson())).toList());
  }

  static Future<List<String>> loadCategories() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_catKey) ?? ['默认', '工作', '学习', '生活', '灵感'];
  }

  static Future<void> saveCategories(List<String> cats) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_catKey, cats);
  }
}

// ── App Entry ──
void main() {
  runApp(const QuickNotesApp());
}

class QuickNotesApp extends StatelessWidget {
  const QuickNotesApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '随手便签',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFFFFA000),
        brightness: Brightness.light,
        useMaterial3: true,
      ),
      home: const HomeScreen(),
    );
  }
}

// ── Home Screen ──
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Note> _notes = [];
  List<String> _categories = ['默认'];
  String _selectedCategory = '全部';
  String _searchQuery = '';
  bool _searching = false;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final notes = await NoteStorage.load();
    final cats = await NoteStorage.loadCategories();
    if (mounted) setState(() { _notes = notes; _categories = cats; });
  }

  List<Note> get _filtered {
    var list = _notes;
    if (_selectedCategory != '全部') {
      list = list.where((n) => n.category == _selectedCategory).toList();
    }
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      list = list.where((n) => n.title.toLowerCase().contains(q) || n.content.toLowerCase().contains(q)).toList();
    }
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  Future<void> _deleteNote(String id) async {
    _notes.removeWhere((n) => n.id == id);
    await NoteStorage.save(_notes);
    _load();
  }

  String _preview(String content, int len) {
    final t = content.replaceAll(RegExp(r'[#*`~>\[\]()!]'), '').trim();
    return t.length > len ? '${t.substring(0, len)}...' : t;
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filtered;
    return Scaffold(
      appBar: _searching
          ? AppBar(
              leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () { setState(() { _searching = false; _searchQuery = ''; }); }),
              title: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(hintText: '搜索便签...', border: InputBorder.none),
                onChanged: (v) => setState(() => _searchQuery = v),
              ),
            )
          : AppBar(
              title: const Text('随手便签'),
              actions: [
                IconButton(icon: const Icon(Icons.search), onPressed: () => setState(() => _searching = true)),
              ],
            ),
      body: Column(
        children: [
          // Category chips
          Container(
            height: 48,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              itemCount: ['全部', ..._categories].length,
              itemBuilder: (_, i) {
                final cat = ['全部', ..._categories][i];
                final selected = _selectedCategory == cat;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(cat, style: TextStyle(fontSize: 13, color: selected ? Colors.white : null)),
                    selected: selected,
                    onSelected: (_) => setState(() => _selectedCategory = selected ? '全部' : cat),
                    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    selectedColor: Theme.of(context).colorScheme.primary,
                    visualDensity: VisualDensity.compact,
                  ),
                );
              },
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.note_add_outlined, size: 64, color: Colors.grey[300]),
                        const SizedBox(height: 16),
                        Text(_searchQuery.isNotEmpty ? '无匹配结果' : '点击右下角新建便签', style: TextStyle(color: Colors.grey[400])),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.all(8),
                    itemCount: filtered.length,
                    itemBuilder: (_, i) {
                      final n = filtered[i];
                      return Dismissible(
                        key: Key(n.id),
                        direction: DismissDirection.endToStart,
                        onDismissed: (_) => _deleteNote(n.id),
                        background: Container(
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 20),
                          color: Colors.red,
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        child: Card(
                          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                          child: ListTile(
                            title: Text(n.title.isEmpty ? '未命名' : n.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (n.content.isNotEmpty) Text(_preview(n.content, 80), maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2), decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(4)), child: Text(n.category, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.primary))),
                                    const SizedBox(width: 8),
                                    Text(_formatDate(n.updatedAt), style: const TextStyle(fontSize: 11, color: Colors.grey)),
                                  ],
                                ),
                              ],
                            ),
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => EditorScreen(note: n, categories: _categories))).then((_) => _load()),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => EditorScreen(categories: _categories)));
          if (result == true) _load();
        },
        child: const Icon(Icons.add),
      ),
    );
  }

  String _formatDate(DateTime d) {
    final now = DateTime.now();
    if (d.year == now.year && d.month == now.month && d.day == now.day) return '今天 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    if (d.year == now.year && d.month == now.month && d.day == now.day - 1) return '昨天';
    return '${d.month}/${d.day}';
  }
}

// ── Editor Screen ──
class EditorScreen extends StatefulWidget {
  final Note? note;
  final List<String> categories;

  const EditorScreen({super.key, this.note, required this.categories});

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  final _titleController = TextEditingController();
  final _contentController = TextEditingController();
  late String _category;
  bool _previewMode = false;

  @override
  void initState() {
    super.initState();
    if (widget.note != null) {
      _titleController.text = widget.note!.title;
      _contentController.text = widget.note!.content;
      _category = widget.note!.category;
    } else {
      _category = '默认';
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final title = _titleController.text.trim();
    final content = _contentController.text.trim();
    final now = DateTime.now();
    final note = Note(
      id: widget.note?.id ?? now.millisecondsSinceEpoch.toString(),
      title: title,
      content: content,
      category: _category,
      createdAt: widget.note?.createdAt ?? now,
      updatedAt: now,
    );
    final notes = await NoteStorage.load();
    final idx = notes.indexWhere((n) => n.id == note.id);
    if (idx >= 0) {
      notes[idx] = note;
    } else {
      notes.add(note);
    }
    await NoteStorage.save(notes);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.note == null ? '新建便签' : '编辑便签'),
        actions: [
          IconButton(
            icon: Icon(_previewMode ? Icons.edit : Icons.visibility),
            onPressed: () => setState(() => _previewMode = !_previewMode),
            tooltip: '预览',
          ),
          IconButton(icon: const Icon(Icons.check), onPressed: _save),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: TextField(
              controller: _titleController,
              decoration: const InputDecoration(hintText: '标题', border: InputBorder.none),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
          // Category selector
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: widget.categories.map((c) => Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  label: Text(c, style: TextStyle(fontSize: 12, color: _category == c ? Colors.white : null)),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                  visualDensity: VisualDensity.compact,
                ),
              )).toList(),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _previewMode
                ? SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: _buildMarkdownPreview(_contentController.text),
                  )
                : TextField(
                    controller: _contentController,
                    maxLines: null,
                    expands: true,
                    textAlignVertical: TextAlignVertical.top,
                    decoration: const InputDecoration(
                      hintText: '支持 Markdown 语法...\n# 标题\n**粗体**\n- 列表',
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.all(16),
                    ),
                    style: const TextStyle(fontSize: 15),
                  ),
          ),
          // Markdown toolbar
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _mdButton('H1', () => _insertMarkdown('# ', '')),
                  _mdButton('H2', () => _insertMarkdown('## ', '')),
                  _mdButton('B', () => _insertMarkdown('**', '**')),
                  _mdButton('I', () => _insertMarkdown('*', '*')),
                  _mdButton('~~', () => _insertMarkdown('~~', '~~')),
                  _mdButton('-', () => _insertMarkdown('- ', '')),
                  _mdButton('>', () => _insertMarkdown('> ', '')),
                  _mdButton('`', () => _insertMarkdown('`', '`')),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mdButton(String label, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }

  void _insertMarkdown(String prefix, String suffix) {
    final text = _contentController.text;
    final sel = _contentController.selection;
    if (sel.start < 0) {
      _contentController.text = '$text$prefix$suffix';
      _contentController.selection = TextSelection.collapsed(offset: _contentController.text.length);
    } else {
      final selected = text.substring(sel.start, sel.end);
      final newText = text.replaceRange(sel.start, sel.end, '$prefix$selected$suffix');
      _contentController.text = newText;
      _contentController.selection = TextSelection.collapsed(offset: sel.start + prefix.length + selected.length);
    }
  }

  Widget _buildMarkdownPreview(String text) {
    final lines = text.split('\n');
    final widgets = <Widget>[];
    for (final line in lines) {
      if (line.startsWith('# ')) {
        widgets.add(Padding(padding: const EdgeInsets.only(top: 16, bottom: 8), child: Text(line.substring(2), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold))));
      } else if (line.startsWith('## ')) {
        widgets.add(Padding(padding: const EdgeInsets.only(top: 12, bottom: 6), child: Text(line.substring(3), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))));
      } else if (line.startsWith('- ')) {
        widgets.add(Padding(padding: const EdgeInsets.only(left: 16, top: 2), child: Text('• ${line.substring(2)}', style: const TextStyle(fontSize: 15))));
      } else if (line.startsWith('> ')) {
        widgets.add(Container(margin: const EdgeInsets.symmetric(vertical: 4), padding: const EdgeInsets.all(8), decoration: BoxDecoration(color: Colors.grey[100], border: Border(left: BorderSide(color: Colors.grey[400]!, width: 3))), child: Text(line.substring(2), style: TextStyle(fontSize: 14, color: Colors.grey[600]))));
      } else if (line.isEmpty) {
        widgets.add(const SizedBox(height: 8));
      } else {
        widgets.add(_parseInline(line));
      }
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: widgets);
  }

  Widget _parseInline(String text) {
    final spans = <InlineSpan>[];
    final regex = RegExp(r'(\*\*.*?\*\*|\*.*?\*|~~.*?~~|`.*?`)');
    int last = 0;
    for (final m in regex.allMatches(text)) {
      if (m.start > last) spans.add(TextSpan(text: text.substring(last, m.start)));
      final raw = m.group(0)!;
      if (raw.startsWith('**')) spans.add(TextSpan(text: raw.substring(2, raw.length - 2), style: const TextStyle(fontWeight: FontWeight.bold)));
      else if (raw.startsWith('~~')) spans.add(TextSpan(text: raw.substring(2, raw.length - 2), style: const TextStyle(decoration: TextDecoration.lineThrough)));
      else if (raw.startsWith('`')) spans.add(TextSpan(text: raw.substring(1, raw.length - 1), style: TextStyle(backgroundColor: Colors.grey[200], fontFamily: 'monospace')));
      else if (raw.startsWith('*')) spans.add(TextSpan(text: raw.substring(1, raw.length - 1), style: const TextStyle(fontStyle: FontStyle.italic)));
      last = m.end;
    }
    if (last < text.length) spans.add(TextSpan(text: text.substring(last)));
    return RichText(text: TextSpan(style: const TextStyle(fontSize: 15, color: Colors.black), children: spans));
  }
}
