# Habitudes, app iPhone native (SwiftUI)

Un tracker d'habitudes 100 % Swift/SwiftUI, inspiré de Streak (le projet Flutter
à la racine de ce dépôt). Aucune dépendance, aucun CocoaPods, aucun Flutter :
on ouvre le projet dans Xcode et on lance.

Il s'installe avec un **Apple ID gratuit**, sans le programme développeur à 99 $.

## Ce qu'il y a dedans

- **Aujourd'hui** : une ligne par habitude, un appui pour cocher, la série 🔥 à côté,
  un anneau de progression du jour et une bande des 60 derniers jours pour revenir
  sur un jour passé. Confettis quand tout est fait.
- **3 types d'habitude** : *À faire* (un appui), *À éviter* (chaque jour sans écart
  compte, on note les écarts) et *Quantité* (objectif + unité, ex. 8 verres d'eau).
- **Fréquences** : tous les jours, certains jours, X fois par semaine, tous les N jours,
  avec une date de début pour remplir le passé.
- **Détail d'une habitude** : série actuelle, record, taux de réussite, total, force de
  l'habitude, grille d'activité façon GitHub, calendrier du mois (toucher = cocher,
  appui long = note du jour).
- **Statistiques** : jours parfaits d'affilée, graphique 7/30/90 jours, classement des
  habitudes par force.
- **Rappels** par habitude, avec un bouton « C'est fait ✓ » dans la notification.
- **Réglages** : thème clair/sombre, couleur principale, réorganiser, archiver,
  export/restauration d'une sauvegarde JSON (Fichiers, iCloud Drive…).
- Tout reste sur le téléphone : pas de compte, pas de pub, pas de suivi.

Pas de widgets d'écran d'accueil : ils demandent un « App Group », que les comptes
gratuits ne peuvent pas créer.

## Installer sur ton iPhone (compte gratuit)

Il faut un Mac avec **Xcode 16 ou plus récent** et un iPhone en **iOS 17 ou plus**.

1. **Récupère le code** sur le Mac (bouton *Code → Download ZIP* sur GitHub, ou
   `git clone`), puis double-clique sur `ios-native/Habitudes.xcodeproj`.
2. **Ajoute ton Apple ID** dans Xcode : *Xcode → Settings… → Accounts → +* →
   *Apple ID*. Une équipe « *Ton nom (Personal Team)* » apparaît.
3. Dans Xcode, clique sur le projet **Habitudes** (en haut à gauche) → cible
   **Habitudes** → onglet **Signing & Capabilities** :
   - coche **Automatically manage signing** ;
   - **Team** : choisis ta *Personal Team*.
   - Si Xcode dit que le *Bundle Identifier* est déjà pris, change la fin
     (ex. `fr.perso.habitudes.tonprenom`).
4. **Branche l'iPhone** en USB (ou même réseau Wi-Fi), déverrouille-le et touche
   **Faire confiance** à l'ordinateur.
5. Sur l'iPhone : **Réglages → Confidentialité et sécurité → Mode développeur** →
   active, puis redémarre. (L'option apparaît après avoir branché l'iPhone à Xcode.)
6. Dans Xcode, en haut, choisis ton iPhone comme destination puis appuie sur **▶︎**
   (`Cmd + R`).
7. Au premier lancement, l'iPhone refuse d'ouvrir l'app : va dans **Réglages →
   Général → VPN et gestion de l'appareil**, touche ton Apple ID puis **Faire
   confiance**. Relance l'app.

C'est installé. 🎉

## Les limites du compte gratuit

| Limite | Ce qu'il faut faire |
| --- | --- |
| L'app expire au bout de **7 jours** | Rebranche l'iPhone et relance avec ▶︎ dans Xcode. Tes habitudes sont **conservées** (même Bundle Identifier = mêmes données). |
| 3 apps « perso » installées en même temps | Largement suffisant ici. |
| Réinstaller après une suppression efface les données | Fais **Réglages → Exporter une sauvegarde** de temps en temps. |

Astuce : après le premier lancement par câble, tu peux cocher *Window → Devices and
Simulators → ton iPhone → Connect via network* pour relancer l'app en Wi-Fi.

## Tester sans iPhone

Dans Xcode, choisis un simulateur (ex. *iPhone 16*) et appuie sur ▶︎ : pas besoin
de compte du tout.

## Organisation du code

```
Habitudes/
  App/       point d'entrée, onglets, notifications
  Model/     Day (jour sans fuseau), Habit, calcul des séries, stockage JSON, rappels
  Views/     Aujourd'hui, détail, éditeur, statistiques, réglages
```

Les données sont un seul fichier `habitudes.json` dans le dossier Documents de l'app,
le même format que la sauvegarde exportée.

---

*Inspiré de [Streak](https://github.com/InlitX/streak) par InlitX (GPLv3). Code Swift
réécrit de zéro ; voir `LICENSE` à la racine du dépôt.*
