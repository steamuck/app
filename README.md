# Steamuck

Steam için tek cihazlı unlock istemcisi. Bu depoda yalnızca kurulum scripti vardır; çalışma dosyaları [Releases](https://github.com/steamuck/app/releases) bölümündeki zip içindedir.

## Kurulum (PowerShell)

Steam’i kapatın, ardından **PowerShell**’de şu komutu çalıştırın:

```powershell
irm https://raw.githubusercontent.com/steamuck/app/main/install.ps1 | iex
```

Script Steam klasörünü bulur, son sürüm DLL zip’ini indirir ve `steamuck.dll`, `dwmapi.dll`, `xinput1_4.dll` dosyalarını kopyalar.

## Kurulum sonrası

1. Steam’i açın.
2. [steamuck.gg](https://steamuck.gg) üzerinden GitHub ile giriş yapıp cihazı bağlayın.
3. Kütüphaneniz senkronize olur; site üzerinden ekleme/silme anlık yansır.

## Manuel kurulum

[Releases](https://github.com/steamuck/app/releases/latest) sayfasından `steamuck-windows-x64.zip` indirip içindeki üç DLL’yi Steam kurulum klasörüne ( `steam.exe` ile aynı yere) kopyalayın.

## Destek

- Site: [steamuck.gg](https://steamuck.gg)
- Sorunlar: [Issues](https://github.com/steamuck/app/issues)
