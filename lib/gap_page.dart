import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'advice.dart';
import 'gap_api.dart';

class GapPage extends StatefulWidget {
  const GapPage(this.input, {super.key});

  final AdviceInput input;

  @override
  State<GapPage> createState() => _GapPageState();
}

class _GapPageState extends State<GapPage> {
  final token = TextEditingController();
  final model = TextEditingController();
  List<String> models = [];
  http.Client? client;
  String? error;
  bool busy = false;
  bool lookup = false;

  @override
  void dispose() {
    client?.close();
    token.clear();
    token.dispose();
    model.dispose();
    super.dispose();
  }

  Future<void> run(bool send) async {
    if (busy) return;
    lookup = !send;
    final key = token.text.trim();
    final id = model.text.trim();
    if (key.isEmpty || (send && (!validModel(id) || id.contains(key)))) {
      setState(() => error = 'Check your API key and model ID.');
      return;
    }
    setState(() {
      busy = !send;
      error = null;
    });
    try {
      if (send) {
        final approved = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            scrollable: true,
            title: const Text('Send to GapGPT?'),
            content: Text(
              'Send the reviewed prompt and analysis to $id via api.gapgpt.ir? '
              'This includes ${widget.input.history.length} earlier analyses, '
              '${widget.input.profile.length} profile fields and '
              '${widget.input.images.length} images. '
              'The service and model provider may retain the data. '
              'Your API account may be charged.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Send request'),
              ),
            ],
          ),
        );
        if (!mounted || approved != true) return;
        setState(() => busy = true);
      }
      final connection = http.Client();
      client = connection;
      final api = GapApi(connection);
      if (send) {
        final text = await api.recommend(key, id, widget.input);
        if (!mounted) return;
        final result = Advice(
          DateTime.now(),
          widget.input.analysis.time,
          'GapGPT · $id',
          text,
        );
        Navigator.pop(context, result);
      } else {
        models = await api.models(key);
      }
    } on GapError catch (e) {
      error = e.message;
    } on TimeoutException {
      error = 'Timed out. Check usage before retrying.';
    } catch (_) {
      error = send
          ? 'Could not read the response. Check usage before retrying.'
          : 'Could not load models. Enter an exact model ID instead.';
    } finally {
      client?.close();
      client = null;
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Use GapGPT API')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const Text(
            'Your key is used only on this screen. Loading models sends it to api.gapgpt.ir without your analysis.',
          ),
          TextField(
            controller: token,
            enabled: !busy,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            keyboardType: TextInputType.visiblePassword,
            decoration: const InputDecoration(labelText: 'GapGPT API key'),
            onChanged: (_) {
              if (models.isNotEmpty) setState(() => models = []);
            },
          ),
          OutlinedButton(
            onPressed: busy ? null : () => run(false),
            child: const Text('Load models'),
          ),
          if (lookup && error != null)
            Semantics(liveRegion: true, child: Text(error!)),
          if (busy && lookup) const LinearProgressIndicator(),
          if (models.isNotEmpty)
            DropdownButton<String>(
              isExpanded: true,
              hint: Text('Choose from ${models.length} models'),
              items: [
                for (final id in models)
                  DropdownMenuItem(value: id, child: Text(id)),
              ],
              onChanged: busy ? null : (id) => model.text = id!,
            ),
          TextField(
            enabled: !busy,
            controller: model,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(labelText: 'Exact model ID'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Choose a chat model. Images require vision support. Web search depends on the provider and model. Verify any cited sources.',
          ),
          const Divider(height: 32),
          Text(
            'Request preview',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          SelectableText(widget.input.message),
          for (final e in widget.input.images.entries) ...[
            Text(e.key),
            Image.memory(e.value, height: 200),
          ],
          if (!lookup && error != null)
            Semantics(liveRegion: true, child: Text(error!)),
          if (busy && !lookup) const LinearProgressIndicator(),
          FilledButton(
            onPressed: busy ? null : () => run(true),
            child: const Text('Review costs and confirm'),
          ),
        ],
      ),
    ),
  );
}
