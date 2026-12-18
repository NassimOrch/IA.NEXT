# Assemblage de la livraison / Release assembly guide

## Français

La livraison complète est distribuée en morceaux ZIP car l'archive dépasse 200 Mo. Téléchargez **tous** les fichiers suivants dans un même dossier :

- `SondeOps_LLM_Research_2_0.zip.part001`
- `SondeOps_LLM_Research_2_0.zip.part002` (et tout morceau `.partNNN` supplémentaire s'il existe)
- `SondeOps_LLM_Research_2_0.zip.sha256`
- `assemble_research2_windows.ps1` ou `assemble_research2.py`

Dans PowerShell, depuis ce dossier :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\assemble_research2_windows.ps1 -Directory . -Stem SondeOps_LLM_Research_2_0
```

Ou, avec Python 3 :

```powershell
py -3.13 .\assemble_research2.py --directory . --stem SondeOps_LLM_Research_2_0
```

Le script concatène les morceaux dans l'ordre numérique, vérifie le SHA-256 complet, puis teste le CRC de chaque entrée ZIP. En cas d'échec, l'archive reconstituée est supprimée. Le fichier `.zip.parts.sha256` permet également de vérifier individuellement les morceaux.

Après assemblage :

```powershell
Expand-Archive .\SondeOps_LLM_Research_2_0.zip -DestinationPath .\extracted
cd .\extracted\SondeOps_LLM_Research_2_0
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

## English

The full release is split into ZIP parts because the archive is larger than 200 MB. Download **all** of the following into the same directory:

- `SondeOps_LLM_Research_2_0.zip.part001`
- `SondeOps_LLM_Research_2_0.zip.part002` (and any additional `.partNNN` files, if present)
- `SondeOps_LLM_Research_2_0.zip.sha256`
- `assemble_research2_windows.ps1` or `assemble_research2.py`

In PowerShell, from that directory:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\assemble_research2_windows.ps1 -Directory . -Stem SondeOps_LLM_Research_2_0
```

Or, using Python 3:

```powershell
py -3.13 .\assemble_research2.py --directory . --stem SondeOps_LLM_Research_2_0
```

The script concatenates parts in numeric order, verifies the full SHA-256, then checks every ZIP entry CRC. On failure, the reconstructed archive is deleted. The `.zip.parts.sha256` file can also be used to verify each part individually.

After assembly:

```powershell
Expand-Archive .\SondeOps_LLM_Research_2_0.zip -DestinationPath .\extracted
cd .\extracted\SondeOps_LLM_Research_2_0
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```
