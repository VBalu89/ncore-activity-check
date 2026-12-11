# nCore Activity Check (Magyar)

[English documentation](README.en.md)

Windows 11-es PowerShell-csomag az nCore-fiók időszakos aktivitásának fenntartásához. Esedékességkor megpróbál bejelentkezni a `https://ncore.pro` oldalra, és csak az nCore oldalon talált profilhivatkozás után rögzíti a sikert. Ha az oldal megváltozott, a belépést elutasítja, vagy biztonsági ellenőrzést mutat, értesítést ad és kézi belépésre vált.

## Funkciók

- 24 órás ellenőrzési időköz.
- Futtatás minden felhasználói bejelentkezéskor (így újraindítás után is), naponta, valamint alvásból/hibernálásból visszatéréskor; sikertelen, esedékes próbálkozás után legfeljebb 24 óránként újrapróbálkozik.
- A jelszó Windows DPAPI `CurrentUser` védelemmel tárolódik.
- Sikerellenőrzés az nCore tartalomoldalán található profilhivatkozással.
- Windows-értesítés és napló; a jelszó és az űrlapértékek nem kerülnek naplóba.
- Az ütemezett ellenőrzés rejtett indítóval fut, hogy ne villanjon fel PowerShell-ablak.
- CAPTCHA-t, Cloudflare-ellenőrzést vagy más biztonsági kaput nem kerül meg.
- `.cmd` indítók telepítéshez, eltávolításhoz, jelszófrissítéshez, azonnali próbához és kézi siker-visszaigazoláshoz.

## Követelmények

- Windows 11
- Windows PowerShell 5.1
- Bejelentkezett Windows-felhasználói munkamenet az értesítéshez és böngésző megnyitásához

## Telepítés

1. Töltsd le vagy klónozd a tárolót egy állandó mappába.
2. Indítsd el az `Install.cmd` fájlt.
3. Add meg a nCore-felhasználónevedet és jelszavadat. A jelszó rejtett bevitellel kérdeződik le, és a Windows DPAPI `CurrentUser` titkosításával kerül a `%LOCALAPPDATA%\nCoreActivityCheck\Data` mappába.
4. A telepítő létrehozza az ütemezett feladatot és az asztali parancsikonokat, majd azonnali próba-belépést indít.

A `.cmd` indítók csak a saját PowerShell-folyamatukra használnak ideiglenes `ExecutionPolicy Bypass` beállítást; a Windows végrehajtási házirendjét nem módosítják.

## Használat

- `Install.cmd` – telepítés vagy frissítés, azonnali próba-belépéssel. Frissítéskor Enterrel hagyd üresen a hitelesítőadat-kéréseket, ha a korábban tárolt adatot meg akarod tartani.
- `Update-Password.cmd` – a jelszó frissítése a DPAPI-val védett helyi adatban. A weboldalon külön módosítsd a jelszót.
- `Run-Now.cmd` – az ellenőrzés azonnali futtatása a 24 órás időköztől függetlenül.
- `Confirm-Success.cmd` – csak sikeres kézi belépés után rögzítsd vele a kézi visszaigazolást.
- `Uninstall.cmd` – az ütemezett feladat és az asztali parancsikonok eltávolítása. A napló és a titkosított adat megmarad.

## Működés és korlátok

A csomag a normál nCore belépési űrlapot használja HTTPS-en. A hitelesítő adatot kizárólag az `ncore.pro` címre küldi, nem adja át másik hostra történő átirányításkor. A sikerességet nem a beküldés HTTP-válasza alapján feltételezi: külön lekéri a bejelentkezés utáni oldalt, és a profilhivatkozást keresi.

Az nCore megváltoztathatja az űrlapot, elutasíthatja a közvetlen HTTP-belépést, vagy CAPTCHA-t/biztonsági ellenőrzést jeleníthet meg. Ilyenkor a program nem próbálja megkerülni az ellenőrzést: értesítést küld, megnyitja a belépési oldalt, és nem frissíti a siker dátumát. Kézi belépés után használd a `Confirm-Success.cmd` fájlt.

A program nem választja ki az nCore „Csökkentett biztonság” opcióját, amely érzékeny adatot tárolhat böngésző-cookie-ban. A DPAPI-védett adat ugyanahhoz a Windows-felhasználói fiókhoz kötött, amely alatt a telepítés történt.

Napló: `%LOCALAPPDATA%\nCoreActivityCheck\activity.log`.

## Felelősség és kapcsolat

Ez egy közösségi, nem hivatalos projekt; nem áll kapcsolatban az nCore-ral. A szoftver „ahogy van” alapon, mindenféle kifejezett vagy vélelmezett garancia nélkül kerül terjesztésre. A használat előtt ellenőrizd a kódot, és tartsd be az nCore szabályait. A licenc részleteit a [LICENSE](LICENSE) fájl tartalmazza.
