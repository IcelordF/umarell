# Umarell

[![Test](https://github.com/IcelordF/umarell/actions/workflows/test.yml/badge.svg)](https://github.com/IcelordF/umarell/actions/workflows/test.yml)

Il cantiere è il tuo desktop. Un pensionato in 3D osserva il mouse con le mani
dietro la schiena. Ogni tanto si sgranchisce le gambe, si avvicina al lavoro
e si ferma a guardare. Se ti prendi una pausa, scuote la testa.

![Umarell cammina sul desktop e si volta](anteprima.webp)

È un salvaschermo da usare mentre lavori. Rimane in primo piano e lascia
passare tutti i clic, anche attraverso la figura. Non modifica il blocco
schermo, il risparmio energetico o l'avvio automatico.

## Installazione su Ubuntu

[Scarica Umarell 0.1.0 per Ubuntu amd64](https://github.com/IcelordF/umarell/raw/main/packages/umarell_0.1.0_amd64.deb)
· [SHA-256](packages/SHA256SUMS)

Versione provata su Ubuntu 26.04, GNOME con XWayland e tre monitor.
Richiede una CPU x86-64 con SSE4.1 e SDL 3.4 o successiva. Nella cartella del
pacchetto scaricato esegui

```sh
sudo apt install ./umarell_0.1.0_amd64.deb
```

Apri **Umarell** dal menu Applicazioni oppure esegui `umarell` in un
terminale grafico. Per rimuoverlo chiudilo dal pannello ed esegui
`sudo apt remove umarell`.

## Come si comporta

- **Sguardo.** La testa segue il puntatore in orizzontale e in verticale.
  Il busto lo segue più lentamente. Ogni tanto l'umarell annuisce.
- **Passeggiate.** Cambia direzione, velocità e durata della sosta. Se
  rileva attività a mouse fermo, la interpreta come possibile digitazione
  e si avvicina alla finestra attiva lungo il bordo inferiore.
- **Più monitor.** Aspetta due secondi consecutivi sullo stesso schermo
  prima di attraversare. Il mouse sceglie il monitor. Se passi oltre o torni indietro, ricomincia il
  conteggio. Durante il passaggio la figura si deforma e sfuma come dietro
  un vetro. Il cambio di monitor avviene quando è completamente invisibile.

![Attraversamento del varco con rifrazione](portale.webp)

Dal menu dell'icona nel pannello puoi fargli fare due passi, cambiare
monitor, scegliere fra cinque colori e tre dimensioni o mandarlo in
**Pausa caffè**. Per chiuderlo scegli **Esci**. Su un desktop privo di area
di notifica puoi usare Ctrl+C nel terminale o `pkill -x umarell`.

## Privacy e limiti

Il programma usa le coordinate del puntatore, i pulsanti del mouse, l'ID e
la geometria della finestra X11 con il focus e il tempo di inattività di
GNOME. Lavora localmente. Non legge i tasti, i titoli delle finestre o il
contenuto dello schermo. L'effetto di rifrazione campiona solo il rendering
dell'umarell. Non richiede accesso a `/dev/input` e non salva la tua attività.

Su Wayland usa XWayland. Le finestre Wayland native possono nascondere a
X11 il mouse o la geometria della finestra. In quel caso usa l'ultima
posizione disponibile e il timer GNOME. Rimane disponibile il cambio manuale
dal menu. Senza il timer GNOME rileva le pause dal movimento del puntatore.
Se l'ambiente di avvio è incompleto, cerca i parametri grafici della stessa
sessione tramite systemd utente. Per funzionare deve avere accesso al desktop.

## Compilazione

Su Ubuntu 26.04, dopo aver scaricato i sorgenti, entra nella cartella del
progetto e installa le dipendenze di compilazione.

```sh
sudo apt install build-essential python3-numpy python3-pil libsdl3-0 \
    libx11-dev libxext-dev libxfixes-dev libsystemd-dev libayatana-appindicator3-1
make
make check
./umarell
```

| Comando | Risultato |
| --- | --- |
| `make check` | Verifica offline di pose, colori, camminata e attraversamento. |
| `./umarell --test` | Test grafico di 190 fotogrammi. Simula una destinazione sul secondo monitor e si chiude da solo. |
| `./umarell --shot posa.png -55 0` | PNG trasparente della figura. Gli ultimi valori sono angolo in gradi e indice del colore da 0 a 4. |
| `make anteprima.webp portale.webp` | Rigenera le animazioni con FFmpeg e dati simulati. |
| `make deb` | Genera il pacchetto in `packages/` con dpkg-deb e il suo SHA-256. |

## Sorgenti e portabilità

Il programma è in assembly x86-64 GNU con sintassi Intel e ABI System V.
`prepara.py` converte lo STL e prepara l'occlusione ambientale, i pesi e le
palette in fase di compilazione. Il binario incorpora tutti i dati e non
richiede Python per funzionare.

| File | Funzione |
| --- | --- |
| `umarell.s`, `sessione.s` | Finestra SDL3, integrazione Linux, menu e avvio. |
| `attenzione.s`, `movimento.s` | Scelta della destinazione, sguardo e andatura. |
| `disegno.s`, `portale.s` | Renderer software 3D, buffer di profondità e rifrazione. |
| `demo.s`, `verifica.py` | Anteprime riproducibili e test. |

Windows e macOS sono porting futuri. Per Windows x64 servono l'ABI Win64,
una finestra trasparente Win32, le API per mouse e focus e un pacchetto
con SDL3. Su macOS servono una finestra AppKit, un menu di stato e il
porting del renderer per ARM64 per una versione nativa Apple Silicon.
Per proporre modifiche apri una issue o una pull request con i test eseguiti.

## Licenze

- Codice di IcelordF sotto [licenza MIT](LICENSE).
- Modello [Umarell lavori in corso](https://www.thingiverse.com/thing:4236739)
  di Mastro Trio (Mastrotrio), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
  Il file STL è stato rinominato. Il programma aggiunge orientamento, colore,
  illuminazione e animazione. Consulta [crediti e modifiche](MODEL-LICENSE.txt)
  e i [metadati originali](https://archive.org/metadata/thingiverse-4236739).

## Test su più sistemi

[GitHub Actions](https://github.com/IcelordF/umarell/actions) esegue a ogni
push e pull request i controlli del modello e del timer di cambio monitor.
Il test chiama direttamente la routine assembly `dwell.S` e verifica, fra
l'altro, che 1.999 ms siano insufficienti e 2.000 ms siano sufficienti.

| Ambiente | Verifiche automatiche |
| --- | --- |
| Ubuntu x86-64 | Programma, rendering, timer, pacchetto e avvio SDL in Xvfb |
| Windows x64 | Dati del modello e timer nativo con ABI Win64 |
| macOS Intel e Apple Silicon | Dati del modello e timer nativo x86-64 o ARM64 |

Solo Ubuntu ha un'applicazione completa. Xvfb simula un solo schermo.
Prima di una release prova anche due monitor fisici. Sposta il puntatore
sull'altro monitor per meno di due secondi e rientra, poi ripeti restando
sull'altro schermo. Controlla che l'attraversamento inizi solo nella seconda
prova, che il focus resti sul programma in uso e che **Esci** funzioni.
