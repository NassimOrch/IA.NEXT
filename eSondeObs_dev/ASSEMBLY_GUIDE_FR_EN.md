# Reconstitution de l'archive fractionnée / Reassembling the split archive

## Français

Le ZIP complet dépasse la limite de taille demandée pour une seule pièce. Téléchargez **toutes** les parties `SmolLM2_DDD_PCH_Hybrid.zip.partNNN` ainsi que `SmolLM2_DDD_PCH_Hybrid.zip.sha256` et le script `assemble_windows.ps1` ou `assemble_parts.py`. Placez tous ces fichiers dans un même dossier.

Sous Windows PowerShell :

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\assemble_windows.ps1
```

Sous Windows, Linux ou macOS avec Python :

```bash
python assemble_parts.py --extract-to extracted
```

Le script concatène les morceaux, vérifie le SHA-256 du ZIP reconstitué et contrôle l'intégrité de l'archive avant extraction. Ne renommez pas les morceaux.

## English

The complete ZIP is larger than the requested single-part size limit. Download **all** `SmolLM2_DDD_PCH_Hybrid.zip.partNNN` files, the `SmolLM2_DDD_PCH_Hybrid.zip.sha256` sidecar and either `assemble_windows.ps1` or `assemble_parts.py`. Place them in the same directory.

Windows PowerShell:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\assemble_windows.ps1
```

Windows, Linux or macOS with Python:

```bash
python assemble_parts.py --extract-to extracted
```

The script concatenates the parts, verifies the reconstructed ZIP SHA-256, checks the archive and optionally extracts it. Do not rename the parts.
