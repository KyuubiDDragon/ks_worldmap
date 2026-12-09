# KS World Map

FiveM-Resource für einen umschaltbaren Straßenatlas und eine frei bewegliche 3D-Kamera. Der Kartenstil gilt für die Minimap, die Vorschau im GTA-Pausenmenü und die Vollbildkarte.

## Installation

1. Den Ordner `ks_worldmap` in das Ressourcenverzeichnis des Servers kopieren.
2. Den Startbefehl in die `server.cfg` eintragen.

   ```cfg
   ensure ks_worldmap
   ```

## Bedienung

| Aktion | Eingabe |
| --- | --- |
| GTA-Karte öffnen | P oder Escape |
| Straßenatlas wechseln | In der Kartenvorschau oder Vollbildkarte auf den Umschalter klicken, linke Umschalttaste oder L3 drücken |
| 3D-Karte öffnen | `/karte 3d` |
| Kartenauswahl öffnen | `/karte picker` |
| 3D-Kamera bewegen | Links ziehen zum Verschieben, rechts ziehen zum Drehen, Mausrad zum Zoomen |
| Wegpunkt in der 3D-Karte setzen | Doppelklick auf die Karte |

Die Kartenwahl wird pro Spieler lokal gespeichert. Befehl, Sprache, Kameragrenzen und eigene Orte lassen sich in `config.lua` ändern.

## Lizenz

Der Resource-Code und die Dokumentation stehen unter der [MIT-Lizenz](LICENSE).

Die Kartentexturen in `stream/` verwenden bestehendes GTA-Kartenmaterial aus dem KyuubiSoft-CAD. Für das zugrunde liegende Kartenmaterial gelten die Rechte der jeweiligen Rechteinhaber.
