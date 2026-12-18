# Assemblage de la livraison / Release assembly guide

## Français

La livraison complète `SondeOps_LLM_Research_3_0.zip` dépasse 200 Mo ; elle est donc divisée en morceaux de moins de 200 Mo. Téléchargez les deux morceaux, les deux fichiers de sommes de contrôle et un script d'assemblage dans le même dossier :

- `SondeOps_LLM_Research_3_0.zip.part001`
- `SondeOps_LLM_Research_3_0.zip.part002`
- `SondeOps_LLM_Research_3_0.zip.sha256` (empreinte de l'archive complète)
- `SondeOps_LLM_Research_3_0.zip.parts.sha256` (empreintes de chaque morceau)
- `assemble_research3_windows.ps1` ou `assemble_research3.py`

Dans PowerShell :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\assemble_research3_windows.ps1
```

Ou avec Python 3 :

```powershell
py -3.13 .\assemble_research3.py
```

Les scripts vérifient d'abord l'empreinte de chaque morceau, concatènent dans l'ordre numérique, vérifient le SHA-256 complet, puis testent le CRC de chaque entrée ZIP. L'archive n'est publiée sous son nom final qu'après réussite de ces contrôles ; un échec entraîne la suppression du fichier temporaire.

Après assemblage :

```powershell
Expand-Archive .\SondeOps_LLM_Research_3_0.zip -DestinationPath .\extracted
cd .\extracted\SondeOps_LLM_Research_3_0
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```

## English

The complete `SondeOps_LLM_Research_3_0.zip` release is larger than 200 MB and is split into parts under 200 MB. Download both parts, both checksum files and one assembly script into the same directory:

- `SondeOps_LLM_Research_3_0.zip.part001`
- `SondeOps_LLM_Research_3_0.zip.part002`
- `SondeOps_LLM_Research_3_0.zip.sha256` (full archive checksum)
- `SondeOps_LLM_Research_3_0.zip.parts.sha256` (individual part checksums)
- `assemble_research3_windows.ps1` or `assemble_research3.py`

In PowerShell:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\assemble_research3_windows.ps1
```

Or using Python 3:

```powershell
py -3.13 .\assemble_research3.py
```

The scripts first verify every part hash, concatenate parts in numeric order, verify the complete SHA-256 and test every ZIP entry CRC. The final archive name is only created after successful validation; a failure removes the temporary file.

After assembly:

```powershell
Expand-Archive .\SondeOps_LLM_Research_3_0.zip -DestinationPath .\extracted
cd .\extracted\SondeOps_LLM_Research_3_0
.\scripts\install_windows.ps1
.\scripts\test_windows.ps1
```
