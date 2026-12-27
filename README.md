# DockFolders

Des dossiers d'apps dans le Dock de macOS, comme sur iOS.

![À gauche, l'icône d'un dossier dans le Dock. À droite, le même dossier ouvert.](docs/apercu.jpg)

Chaque dossier est un carré translucide qui montre les miniatures de ses apps. Un clic l'ouvre en grand au-dessus du Dock, et un clic sur une app la lance.

## Installation

Configuration requise : un Mac Apple Silicon sous macOS 26 ou plus récent.

1. Télécharger `DockFolders.dmg` depuis la [dernière version](https://github.com/odyssealabs/dockfolders/releases/latest).
2. Ouvrir le fichier et glisser **DockFolders** dans **Applications**.
3. Lancer l'app. macOS la bloque la première fois, car elle n'est pas notariée par Apple.
4. Dans **Réglages Système > Confidentialité et sécurité**, cliquer sur **Ouvrir quand même**.

L'app peut aussi être [compilée depuis les sources](#compiler), ce qui évite cette étape.

## Utilisation

1. Créer un dossier avec **+** (ou ⌘N) et le nommer.
2. Choisir ses apps avec **Ajouter**, ou les glisser depuis le Finder. L'ordre se change par glisser-déposer.
3. Cliquer sur **Ajouter au Dock**.

Après une modification, le bouton **Mettre à jour le Dock** applique les changements sans déplacer le dossier. À chaque ajout ou mise à jour, le Dock disparaît un instant, le temps de se relancer.

Un dossier ouvert se referme avec un clic à côté, un nouveau clic sur son icône ou la touche Échap.

## Comment ça marche

macOS n'a pas d'API pour ajouter ce type de dossier au Dock. DockFolders s'en approche ainsi :

- **Un dossier est une mini-app.** L'app de gestion se copie elle-même avec un fichier `folder.json`. Au lancement, la présence de ce fichier décide du rôle : dossier du Dock ou app de gestion.
- **L'icône est posée comme icône personnalisée**, comme depuis la fenêtre d'informations du Finder. Fournie normalement par l'app, une icône translucide reçoit une plaque grise opaque.
- **L'ajout au Dock modifie les réglages `com.apple.dock`**, puis relance le Dock. La liste précédente est d'abord enregistrée dans `dock-precedent.plist`.
- **L'animation part de la position de la souris**, ce qui évite de demander l'accès Accessibilité.

Les données sont dans `~/Library/Application Support/DockFolders`. L'app ne se connecte pas à Internet.

## Limites

- Le nom du dossier n'apparaît sous l'icône qu'au survol, comme pour toute app du Dock.
- L'icône montre les 9 premières apps ; le dossier ouvert les montre toutes.
- Une app lancée depuis un dossier apparaît aussi dans le Dock tant qu'elle est ouverte.
- Superposer deux icônes dans le Dock ne crée pas de dossier, contrairement à iOS.
- L'interface n'existe qu'en français.

## Compiler

La compilation demande Xcode avec le SDK macOS 26 ou plus récent.

```bash
git clone https://github.com/odyssealabs/dockfolders.git
cd dockfolders
./build.sh   # build/DockFolders.app
./dmg.sh     # build/DockFolders.dmg
```

| Dossier | Contenu |
| --- | --- |
| `Sources/Gestion` | L'app de gestion : interface, création des mini-apps, accès au Dock |
| `Sources/Dossier` | Le dossier du Dock : panneau, géométrie, animation |
| `Sources/Shared` | Le modèle et le dessin de l'icône |
| `Outils` | Le script qui dessine l'icône de l'app |

## Désinstaller

1. Supprimer les dossiers dans l'app, ce qui les retire du Dock.
2. Mettre à la corbeille DockFolders et `~/Library/Application Support/DockFolders`.

## Licence

[GPL-3.0](LICENSE)
