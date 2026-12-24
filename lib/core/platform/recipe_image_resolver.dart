import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'http_text.dart';

/// Recherche automatiquement une VRAIE photo de plat (TheMealDB + Wikipédia FR/EN)
/// lorsque `image_url` est absent ou invalide, avec cache local persistant.
class RecipeImageResolver {
  RecipeImageResolver._();

  static const _cachePrefsKey = 'smartpanier_recipe_photo_cache_v1';
  static final Map<String, String> _memoryCache = {};
  static final Map<String, Future<String?>> _inFlight = {};
  static bool _cacheLoaded = false;

  static Future<void> _ensureCacheLoaded() async {
    if (_cacheLoaded) return;
    _cacheLoaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cachePrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        decoded.forEach((k, v) {
          if (v is String && v.isNotEmpty) _memoryCache[k] = v;
        });
      }
    } catch (_) {}
  }

  static Future<void> _saveToCache(String key, String url) async {
    _memoryCache[key] = url;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_cachePrefsKey, jsonEncode(_memoryCache));
    } catch (_) {}
  }

  /// Extrait des mots-clés simples du titre français pour interroger TheMealDB / Wikipédia.
  static List<String> _candidateTerms(String title) {
    final lower = title.toLowerCase();
    final map = <RegExp, String>{
      RegExp(r'lasagne'): 'lasagne',
      RegExp(r'bolognaise|bolognese'): 'bolognese',
      RegExp(r'carbonara'): 'carbonara',
      RegExp(r'p[âa]te.*poulet|poulet.*p[âa]te'): 'alfredo',
      RegExp(r'saumon'): 'baked salmon',
      RegExp(r'omelette.*pomme|tortilla'): 'spanish tortilla',
      RegExp(r'omelette'): 'omelette',
      RegExp(r'chili|chilli'): 'chili',
      RegExp(r'curry.*poulet|poulet.*curry'): 'chicken curry',
      RegExp(r'poulet.*r[ôo]ti'): 'roast chicken',
      RegExp(r'couscous'): 'couscous',
      RegExp(r'ratatouille'): 'ratatouille',
      RegExp(r'quiche'): 'quiche',
      RegExp(r'risotto'): 'risotto',
      RegExp(r'pizza'): 'pizza',
      RegExp(r'burger'): 'burger',
      RegExp(r'tacos'): 'tacos',
      RegExp(r'fajita'): 'fajita',
      RegExp(r'gratin'): 'gratin',
      RegExp(r'soupe|velout[ée]'): 'soup',
      RegExp(r'salade.*c[ée]sar'): 'caesar salad',
      RegExp(r'tartiflette'): 'tartiflette',
      RegExp(r'bourguignon'): 'beef bourguignon',
      RegExp(r'blanquette'): 'blanquette de veau',
      RegExp(r'croque'): 'croque monsieur',
      RegExp(r'cr[êe]pe'): 'crepe',
      RegExp(r'tiramisu'): 'tiramisu',
      RegExp(r'mousse.*chocolat'): 'chocolate mousse',
      RegExp(r'gnocchi'): 'gnocchi',
      RegExp(r'poke'): 'poke bowl',
      RegExp(r'ramen'): 'ramen',
      RegExp(r'wok|nouille'): 'noodles',
      RegExp(r'poulet'): 'chicken',
      RegExp(r'b[œo]uf|steak'): 'beef',
      RegExp(r'cabillaud|poisson|colin|dorade'): 'fish',
      RegExp(r'p[âa]te'): 'pasta',
      RegExp(r'riz'): 'rice',
    };

    final found = <String>[];
    for (final entry in map.entries) {
      if (entry.key.hasMatch(lower)) found.add(entry.value);
    }
    return found;
  }

  static Future<String?> _queryMealDb(String query) async {
    final url =
        'https://www.themealdb.com/api/json/v1/1/search.php?s=${Uri.encodeQueryComponent(query)}';
    final raw = await HttpText.get(url);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final meals = decoded['meals'];
      if (meals is List && meals.isNotEmpty) {
        final first = meals.first as Map<String, dynamic>;
        final thumb = first['strMealThumb'] as String?;
        if (thumb != null && thumb.startsWith('https://')) return thumb;
      }
    } catch (_) {}
    return null;
  }

  static Future<String?> _queryWikipediaExact(String lang, String title) async {
    final url =
        'https://$lang.wikipedia.org/w/api.php?action=query&format=json&origin=*&titles=${Uri.encodeQueryComponent(title)}&prop=pageimages&piprop=thumbnail&pithumbsize=800';
    final raw = await HttpText.get(url);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      final pages = decoded['query']?['pages'];
      if (pages is Map) {
        for (final entry in pages.values) {
          if (entry is Map) {
            final src = entry['thumbnail']?['source'] as String?;
            if (src != null && src.startsWith('https://')) return src;
          }
        }
      }
    } catch (_) {}
    return null;
  }

  /// Retourne une URL HTTPS réelle pour le plat, ou `null` si introuvable/hors-ligne.
  static Future<String?> resolve(String title) async {
    final key = title.trim().toLowerCase();
    if (key.isEmpty) return null;
    await _ensureCacheLoaded();

    final cached = _memoryCache[key];
    if (cached != null) return cached;

    return _inFlight.putIfAbsent(key, () async {
      try {
        final terms = _candidateTerms(title);

        // 1) TheMealDB (100% vraies photos culinaires appétissantes)
        for (final term in terms) {
          final mealUrl = await _queryMealDb(term);
          if (mealUrl != null) {
            await _saveToCache(key, mealUrl);
            return mealUrl;
          }
        }

        // 2) Wikipédia exact (FR puis EN) pour plats français/européens
        final firstWord = title.trim().split(RegExp(r'\s+')).take(2).join(' ');
        for (final candidate in [title.trim(), firstWord, ...terms]) {
          final frUrl = await _queryWikipediaExact('fr', candidate);
          if (frUrl != null) {
            await _saveToCache(key, frUrl);
            return frUrl;
          }
        }
        for (final term in terms.take(2)) {
          final enUrl = await _queryWikipediaExact('en', term);
          if (enUrl != null) {
            await _saveToCache(key, enUrl);
            return enUrl;
          }
        }
      } finally {
        _inFlight.remove(key);
      }
      return null;
    });
  }
}
