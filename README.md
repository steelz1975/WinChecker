[README.md](https://github.com/user-attachments/files/35949722/README.md)
# WinChecker

Script PowerShell che verifica, sul PC da aggiornare, se la macchina è pronta per il passaggio da Windows 10 a Windows 11 (compreso il controllo di compatibilità eseguito dall'installer della ISO).

Non installa nulla e non modifica il sistema: legge soltanto le informazioni di sistema e mostra un report a colori.

<img width="1116" height="627" alt="Info" src="https://github.com/user-attachments/assets/1b133d31-7c23-41c4-a9d1-bc3e16a41254" />

## Cosa controlla

| Voce | Cosa viene letto | Esito |
|---|---|---|
| Sistema operativo | Edizione, architettura, versione (es. 22H2), build completa con revisione, lingua di visualizzazione | Informativo |
| Base di partenza | Numero di build di Windows | OK da Windows 10 build 19041 (2004) in su; NO sotto; "Già Windows 11" da build 22000 |
| Processore | Nome del modello | Informativo |
| CPU supportata | Valutazione del modello (vedi sotto) | OK / NO / da verificare |
| Architettura 64 bit | Architettura del sistema operativo | OK / NO |
| Core / Frequenza | Core fisici e frequenza massima | OK con almeno 2 core e 1 GHz |
| RAM | Memoria fisica installata | OK da 7.6 GB (soglia per 8 GB), altrimenti NO |
| TPM 2.0 | Modulo TPM rilevato da Windows | OK se versione 2.0 e attivo; avviso se presente ma disattivo; NO se assente o 1.2 |
| Firmware / Secure Boot | Modalità UEFI o BIOS legacy e stato di Secure Boot | UEFI = OK; BIOS legacy = NO; Secure Boot disattivo = avviso |
| Capacità disco | Dimensione totale del disco di sistema | OK da 64 GB |
| Spazio libero | Spazio libero sul disco di sistema | Tre livelli (vedi sotto) |

## Livelli di spazio libero

| Spazio libero | Esito | Significato |
|---|---|---|
| 30 GB o più | OK (verde) | Nessun problema per l'upgrade |
| Da 20 a 30 GB | Avviso (giallo) | L'upgrade potrebbe bloccarsi: non consigliato avviarlo |
| Sotto 20 GB | NO (rosso) | Insufficiente: liberare spazio prima di aggiornare |

Durante l'aggiornamento Windows crea cartelle temporanee e `Windows.old` (per il ripristino): per questo serve più spazio del minimo teorico. Le soglie sono indicative e basate sull'esperienza, non su un valore ufficiale Microsoft.

## Valutazione del processore

L'elenco ufficiale Microsoft dei processori supportati è molto lungo e cambia nel tempo, quindi lo script usa una regola per generazione ricavata dal nome del modello:

- **Intel Core:** supportato dall'8ª generazione in poi (inclusi Core Ultra e le nuove serie Core 3/5/7). Gestite alcune eccezioni della 7ª generazione (Core X-series e i7-7820HQ).
- **AMD Ryzen:** supportato da Zen+ in poi, cioè serie 3000 e successive. Per la serie 2000 sono supportati i modelli desktop, mentre quelli mobile e APU (suffissi U, H, G) no. La serie 1000 non è supportata.
- **Altri modelli** (Pentium, Celeron, Atom, Xeon, EPYC, Athlon e così via): esito "da verificare", da controllare a mano sull'elenco ufficiale:
  https://learn.microsoft.com/windows-hardware/design/minimum/windows-processor-requirements

## Come si usa

1. Copia i file sul PC da controllare (anche da chiavetta USB), tenendoli nella stessa cartella.
2. Fai doppio clic sul file `.bat` di avvio, oppure lancia lo script da PowerShell.
3. Conferma la richiesta di permessi di amministratore: servono per leggere lo stato del TPM.
4. Leggi il report e premi Invio per chiudere.

Lo script si rilancia da solo con i privilegi di amministratore se non li ha già, e aggira la restrizione sull'esecuzione degli script solo per la propria esecuzione (`-ExecutionPolicy Bypass`), senza cambiare le impostazioni del PC.

### Esempio di avvio da PowerShell con soglie personalizzate

```powershell
.\Verifica-Win11.ps1 -SpazioLiberoOkGB 35 -SpazioLiberoMinGB 25
```

## Parametri

| Parametro | Predefinito | Descrizione |
|---|---|---|
| `-SpazioLiberoOkGB` | 30 | Da questo valore in su lo spazio libero è considerato adeguato |
| `-SpazioLiberoMinGB` | 20 | Sotto questo valore lo spazio libero è insufficiente; tra le due soglie compare l'avviso |

## Legenda dei risultati

| Etichetta | Colore | Significato |
|---|---|---|
| `[ OK ]` | Verde | Requisito soddisfatto |
| `[ NO ]` | Rosso | Requisito non soddisfatto |
| `[ ?? ]` | Giallo | Da verificare a mano o da sistemare |
| `[ i  ]` | Azzurro | Solo informazione |

In fondo al report compare il riepilogo:

- **Rosso:** numero di requisiti non soddisfatti.
- **Giallo:** nessun blocco, ma ci sono punti da verificare manualmente.
- **Verde:** il PC sembra pronto per l'aggiornamento.

## Personalizzazioni utili

Le soglie si cambiano direttamente nel codice, nelle sezioni indicate dai commenti del file:

- **RAM:** nella sezione `RAM` modifica il valore confrontato con `$ram` (7.6 per 8 GB, 3.8 per 4 GB). Il valore è leggermente più basso del nominale perché Windows riporta un po' meno della RAM installata, a causa della memoria riservata alla scheda video integrata.
- **Build minima di Windows 10:** nella sezione `Sistema operativo` modifica il valore 19041. Per partire con più margine di sicurezza dalla 22H2 usa 19045.

## Limiti

- Il controllo del processore è una stima basata sul nome del modello: in caso di dubbio vale l'elenco ufficiale Microsoft e il controllo dell'installer.
- Il controllo del firmware si basa sulla risposta di `Confirm-SecureBootUEFI`. Se non è determinabile, lo script lo segnala con un avviso invece di dare un falso errore: in quel caso verifica con `msinfo32` (voci "Modalità BIOS" e "Stato avvio protetto").
- I requisiti hardware sono quelli noti di Windows 11. Se per una versione specifica (come la 26H2) Microsoft li ha modificati, consulta la documentazione ufficiale.
- Lo script non verifica driver, software incompatibile o blocchi di Windows Update, che l'installer può comunque segnalare.

## Requisiti dello script

- Windows 10 o 11 con PowerShell 5.1 (già incluso nel sistema).
- Diritti di amministratore (richiesti in automatico).
- Nessuna installazione o connessione a Internet.
