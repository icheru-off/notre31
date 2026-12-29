# Notre 31 décembre

Une app pour passer le réveillon sur les Champs-Élysées sans stress : trajet aller, où se placer selon la foule, station la plus calme pour rentrer, recalculés en direct.

- `site/` : la webapp (HTML, CSS, JavaScript, un petit relais PHP). Fonctionne sans réseau une fois ouverte.
- `ios/` : l'app iPhone (SwiftUI, Live Activity, Dynamic Island). Elle exécute le même moteur que le site.
- `site/engine.js` : le moteur de calcul (temps entre chaque étape, foule estimée, risque de fermeture, derniers métros).

Gratuit et non commercial, sous licence MIT. Contact : https://fixit-service.fr

## Données

- Métros en direct et alertes : [Transitous](https://transitous.org/sources), Île-de-France Mobilités.
- Carte et trajets à pied : © OpenMapTiles, © OpenStreetMap, [OpenFreeMap](https://openfreemap.org).
- Fermetures : RATP, Préfecture de police, Mairie du 8e. Historique 2022 à 2026.
- Polices : Unbounded et Atkinson Hyperlegible Next (SIL Open Font License 1.1).

L'affluence est une estimation, corrigée par les signalements : aucune source publique ne la mesure en direct.

## Compiler l'app iPhone

`brew install xcodegen && cd ios && xcodegen generate`, puis ouvrir `Notre31.xcodeproj`. La compilation automatique produit un `.ipa` non signé, à installer avec Sideloadly ou AltStore.
