/// Modèle d'un article courant prédéfini (basculable en 1 tap dans "Mes articles").
class CommonArticleTemplate {
  const CommonArticleTemplate({
    required this.name,
    required this.categoryKeyword,
    required this.defaultUnit,
  });

  final String name;
  final String categoryKeyword;
  final String defaultUnit;
}

class CommonArticlesLibrary {
  CommonArticlesLibrary._();

  static const List<CommonArticleTemplate> all = [
    // Fruits & Légumes
    CommonArticleTemplate(name: 'Bananes', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Pommes', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Citrons', categoryKeyword: 'fruit', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Oranges', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Avocats', categoryKeyword: 'fruit', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Tomates', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Tomates cerises', categoryKeyword: 'fruit', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Carottes', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Pommes de terre', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Oignons', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Ail', categoryKeyword: 'fruit', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Courgettes', categoryKeyword: 'fruit', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Salade', categoryKeyword: 'fruit', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Concombre', categoryKeyword: 'fruit', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Épinards frais', categoryKeyword: 'fruit', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Champignons', categoryKeyword: 'fruit', defaultUnit: 'pack'),

    // Boulangerie
    CommonArticleTemplate(name: 'Baguette', categoryKeyword: 'boulangerie', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Pain au levain', categoryKeyword: 'boulangerie', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Pain de mie', categoryKeyword: 'boulangerie', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Croissants', categoryKeyword: 'boulangerie', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Brioche', categoryKeyword: 'boulangerie', defaultUnit: 'pièce'),

    // Frais & Crèmerie
    CommonArticleTemplate(name: 'Lait demi-écrémé', categoryKeyword: 'frais', defaultUnit: 'L'),
    CommonArticleTemplate(name: 'Œufs bio', categoryKeyword: 'frais', defaultUnit: 'boîte'),
    CommonArticleTemplate(name: 'Beurre doux', categoryKeyword: 'frais', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Crème fraîche', categoryKeyword: 'frais', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Yaourts nature', categoryKeyword: 'frais', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Fromage râpé', categoryKeyword: 'frais', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Comté', categoryKeyword: 'frais', defaultUnit: 'g'),
    CommonArticleTemplate(name: 'Mozzarella', categoryKeyword: 'frais', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Jambon blanc', categoryKeyword: 'frais', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Lardons', categoryKeyword: 'frais', defaultUnit: 'pack'),

    // Viandes & Poissons
    CommonArticleTemplate(name: 'Filets de poulet', categoryKeyword: 'viande', defaultUnit: 'g'),
    CommonArticleTemplate(name: 'Steaks hachés', categoryKeyword: 'viande', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Pavés de saumon', categoryKeyword: 'viande', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Crevettes', categoryKeyword: 'viande', defaultUnit: 'g'),

    // Épicerie salée
    CommonArticleTemplate(name: 'Pâtes', categoryKeyword: 'épicerie', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Riz basmati', categoryKeyword: 'épicerie', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Sauce tomate', categoryKeyword: 'épicerie', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Lentilles', categoryKeyword: 'épicerie', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Thon en boîte', categoryKeyword: 'épicerie', defaultUnit: 'boîte'),

    // Huiles & Condiments
    CommonArticleTemplate(name: 'Huile d’olive', categoryKeyword: 'huile', defaultUnit: 'L'),
    CommonArticleTemplate(name: 'Vinaigre balsamique', categoryKeyword: 'huile', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Farine', categoryKeyword: 'huile', defaultUnit: 'kg'),
    CommonArticleTemplate(name: 'Sel', categoryKeyword: 'huile', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Poivre', categoryKeyword: 'huile', defaultUnit: 'pièce'),

    // Petit-déj & Sucré
    CommonArticleTemplate(name: 'Café', categoryKeyword: 'petit-déj', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Thé', categoryKeyword: 'petit-déj', defaultUnit: 'boîte'),
    CommonArticleTemplate(name: 'Céréales', categoryKeyword: 'petit-déj', defaultUnit: 'boîte'),
    CommonArticleTemplate(name: 'Chocolat noir', categoryKeyword: 'petit-déj', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Confiture', categoryKeyword: 'petit-déj', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Sucre', categoryKeyword: 'petit-déj', defaultUnit: 'kg'),

    // Apéro & Snacks
    CommonArticleTemplate(name: 'Olives', categoryKeyword: 'apéro', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Houmous', categoryKeyword: 'apéro', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Chips', categoryKeyword: 'apéro', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Biscuits apéro', categoryKeyword: 'apéro', defaultUnit: 'boîte'),

    // Boissons
    CommonArticleTemplate(name: 'Eau plate', categoryKeyword: 'boisson', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Eau pétillante', categoryKeyword: 'boisson', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Jus d’orange', categoryKeyword: 'boisson', defaultUnit: 'L'),
    CommonArticleTemplate(name: 'Jus de pomme', categoryKeyword: 'boisson', defaultUnit: 'L'),
    CommonArticleTemplate(name: 'Lait d’avoine', categoryKeyword: 'frais', defaultUnit: 'L'),
    CommonArticleTemplate(name: 'Bières', categoryKeyword: 'boisson', defaultUnit: 'pack'),

    // Surgelés
    CommonArticleTemplate(name: 'Petits pois surgelés', categoryKeyword: 'surgel', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Haricots verts surgelés', categoryKeyword: 'surgel', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Frites surgelées', categoryKeyword: 'surgel', defaultUnit: 'sachet'),
    CommonArticleTemplate(name: 'Pizza surgelée', categoryKeyword: 'surgel', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Glace', categoryKeyword: 'surgel', defaultUnit: 'boîte'),

    // Hygiène & Beauté
    CommonArticleTemplate(name: 'Gel douche', categoryKeyword: 'hygiène', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Shampoing', categoryKeyword: 'hygiène', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Dentifrice', categoryKeyword: 'hygiène', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Savon mains', categoryKeyword: 'hygiène', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Mouchoirs', categoryKeyword: 'hygiène', defaultUnit: 'boîte'),

    // Maison & Entretien
    CommonArticleTemplate(name: 'Papier toilette', categoryKeyword: 'maison', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Essuie-tout', categoryKeyword: 'maison', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Lessive', categoryKeyword: 'maison', defaultUnit: 'L'),
    CommonArticleTemplate(name: 'Liquide vaisselle', categoryKeyword: 'maison', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Éponges', categoryKeyword: 'maison', defaultUnit: 'lot'),
    CommonArticleTemplate(name: 'Sacs poubelle', categoryKeyword: 'maison', defaultUnit: 'lot'),

    // Fêtes & Cadeaux
    CommonArticleTemplate(name: 'Papier cadeau', categoryKeyword: 'fêtes', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Carte d’anniversaire', categoryKeyword: 'fêtes', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Bougies d’anniversaire', categoryKeyword: 'fêtes', defaultUnit: 'pack'),
    CommonArticleTemplate(name: 'Ballons déco', categoryKeyword: 'fêtes', defaultUnit: 'lot'),
    CommonArticleTemplate(name: 'Chocolats de Noël', categoryKeyword: 'fêtes', defaultUnit: 'boîte'),
    CommonArticleTemplate(name: 'Décorations de Noël', categoryKeyword: 'fêtes', defaultUnit: 'lot'),
    CommonArticleTemplate(name: 'Coffret parfum', categoryKeyword: 'fêtes', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Livre', categoryKeyword: 'fêtes', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Bouquet de fleurs', categoryKeyword: 'fêtes', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Jeu de société', categoryKeyword: 'fêtes', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Bon cadeau', categoryKeyword: 'fêtes', defaultUnit: 'pièce'),
    CommonArticleTemplate(name: 'Bouteille de champagne', categoryKeyword: 'boisson', defaultUnit: 'pièce'),
  ];
}
