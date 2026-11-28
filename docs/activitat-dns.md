# Activitat DNS (dns01 amb BIND9)

## Que es desplega

- Contenidor LXC `dns01` (Terraform, mateix projecte que `kea01`), IP `10.7.0.137` per reserva DHCP de Kea.
- Rol d'Ansible `bind_dns`: instal.la BIND9, genera la configuracio i les zones a partir de plantilles i les dades de `configs/address-plan.tsv`, les valida i les aplica.
- Rol `kea_dhcp`: llegeix els hosts del grup `terraform_services` de l'inventari generat i crea una reserva per a cada servei (tambe `kea01` i `dns01`).
- Ordre: Terraform crea dns01, Kea reserva la IP, dns01 obte el lease i despres es configura BIND (no abans).

## Zones autoritatives

| Zona | Contingut |
|---|---|
| `delegacio7.com` | `websrv` (10.7.0.197, DMZ) |
| `delegacio7.lan` | `websrv`, `dbsrv`, `infosrv`, `pve01`, `kea01`, `dns01` i delegacions de planta |
| `planta00.delegacio7.lan` | `printer`, `expo1`..`expo4` |
| `planta01.delegacio7.lan` | `printer` (10.7.1.65) |
| `planta02.delegacio7.lan` | `printer` (10.7.2.65) |
| `planta03.delegacio7.lan` | `printer` (10.7.3.65), `dir1`..`dir3` |

- La Direccio pertany a la planta 3: `dir1`..`dir3` son `10.7.3.130`, `.131` i `.132` (segment `pl3_direccio`), reservats a Kea amb MAC `08:00:27:07:00:11`..`13`.
- Els noms i les IP surten de la mateixa font (`address-plan.tsv`), igual que les reserves de Kea, per mantenir coherents pla, DHCP i DNS.
- Dades dels noms: `group_vars/bind_dns/dns.yml` (`bind_zones`, `bind_names`). El rol falla si un nom no existeix al pla.

## Decisions i justificacio

- **Autoritatiu i recursiu en un sol servidor.** Per la mida del laboratori n'hi ha prou amb `dns01`. Es separa per politica: les zones son autoritatives per a tothom de la xarxa i la recursio (`allow-recursion`, `allow-query-cache`) nomes es permet a l'ACL `vcorp_trusted` (`10.7.0.0/16` i `127.0.0.1`). Aixi no es un resolutor obert.
- **Reenviament.** Els dominis externs es reenvien a `8.8.8.8` amb `forward only`.
- **Sense transferencies de zona** (`allow-transfer { none; }`): hi ha un sol servidor primari i cap secundari; si n'hi hagues, caldria limitar-les per IP.
- **TTL 3600** per defecte: les dades canvien poc i es redueix la carrega. SOA: refresh 3600, retry 900, expire 604800 i TTL negatiu 300 (un error es corregeix rapid).
- **Serial** derivat d'un SHA1 del contingut: es determinista (si no canvia res, no canvia el fitxer ni es recarrega BIND). Es valid amb un unic primari; no es monotonic.
- **Versio ocultada** (`version "none"`) i `dnssec-validation auto`.

## Seguretat i operacio

- Zones a `/etc/bind/zones` (directori `root:bind 0750`, fitxers `root:bind 0640`). BIND no pot modificar-les.
- Logs de `named` a journald: `journalctl -u named`.
- El contenidor no porta tallafocs propi; l'acces el limiten les ACL de BIND i el filtratge de xarxa del laboratori. Escolta al port 53 UDP/TCP.
- Els fitxers es validen abans d'aplicar-se (`named-checkzone` i `named-checkconf` via `validate:`), el rol fa `named-checkconf -z` i la configuracio es recarrega amb un handler (`reload`) nomes si ha canviat.

## Incidencies resoltes

- `dns01` rep per DHCP el DNS `10.7.0.137` (ell mateix) abans de tenir BIND, i `apt` fallava. El rol fa servir `8.8.8.8` temporalment si no resol, i despres deixa el `resolv.conf` definitiu.
- Despres d'un reinici Kea quedava sense sockets (`eth0 is down`). S'han afegit les opcions `service-sockets-*` de reintent a `interfaces-config`.

## Validacio feta

- Terraform: el pla va crear nomes `dns01`; una segona execucio dona `No changes`.
- Ansible: segona execucio amb `changed=0` a kea01, dns01 i els quatre routers. Kea te 16 reserves, sense duplicats.
- `dns01` obte `10.7.0.137` per reserva i el manté en renovar i despres de reiniciar el contenidor.
- Resolucio des dels routers (un per segment): `printer.plantaNN.delegacio7.lan` dona `10.7.<N>.65`, `websrv.delegacio7.com` dona `10.7.0.197` i `example.com` es resol pel reenviador.
- Desplegament complet: `make deploy_dns`.
