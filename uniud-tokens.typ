// =============================================================================
// UniUD design tokens
// =============================================================================
//
// Colori, loghi e temi di colorazione del codice: tutto cio' che l'identita'
// visiva fissa una volta e che vale per qualunque supporto. Le slide
// (`uniud-theme.typ`) e la dispensa A4 (`uniud-handout.typ`) partono da qui,
// cosi' i due formati non possono divergere.
//
// Riferimenti: "Manuale di identita' visiva UniUD", p. 037 (palette di stampa)
// e p. 148 (palette web).

// -----------------------------------------------------------------------------
// Palette corporate
// -----------------------------------------------------------------------------

/// Blu UNIUD, Pantone 072 U. The manual prescribes #0000ff both for print and
/// for the web; the shipped PowerPoint master actually uses #0433ff, exported
/// below as `uniud-blue-ppt` for pixel comparisons with the corporate deck.
#let uniud-blue = rgb("#0000FF")
#let uniud-blue-ppt = rgb("#0433FF")

/// Grigio UNIUD, Pantone 877 U (print) and its web counterpart.
#let uniud-gray = rgb("#B3B6B7")
#let uniud-gray-web = rgb("#CDCDCE")

#let uniud-black = rgb("#000000")
#let uniud-white = rgb("#FFFFFF")

/// 70 % black, the "grigio scuro" the manual uses for secondary text.
#let uniud-dark-gray = rgb("#4D4D4D")

// -----------------------------------------------------------------------------
// Artwork
// -----------------------------------------------------------------------------

#let _full-logo-blue = "assets/uniud-full-blue.svg"
#let _full-logo-white = "assets/uniud-full-white.svg"
#let _compact-logo-blue = "assets/uniud-compact-blue.png"
#let _compact-logo-white = "assets/uniud-compact-white.png"

// Il solo sigillo, ritagliato dal logotipo esteso. Serve al marchio di
// dipartimento della carta intestata, che il manuale compone come sigillo piu'
// acronimo invece che come artwork a se' stante.
#let _seal-blue = "assets/uniud-sigillo-blu.svg"
#let _seal-white = "assets/uniud-sigillo-bianco.svg"

// -----------------------------------------------------------------------------
// Secondo logo: l'ente partner
// -----------------------------------------------------------------------------
//
// Il logo di un partner puo' stare accanto a quello UniUD, dopo un filetto
// verticale, ovunque il tema metta un logo. Quello UniUD conserva misura e
// posizione del manuale; il partner si adatta.
//
// Il tema non ricolora mai il logo altrui: sui fondi scuri vuole la versione
// negativa e, se non c'e', mette quella a colori su una targhetta bianca.

#let _partner-files = ("logo", "negative", "compact", "compact-negative")
#let _partner-keys = _partner-files + ("scale", "rule")

// Una stringa arriverebbe a `image` da dentro il pacchetto, che la cercherebbe
// fra i propri file: si ferma qui, con un messaggio che dice cosa scrivere.
#let _partner-art(key, value) = {
  if value == none or type(value) == content { return value }
  if type(value) == str {
    panic(
      "partner: `" + key + "` e' una stringa, ma i percorsi si risolvono "
        + "dentro il pacchetto; passare image(\"" + value + "\")",
    )
  }
  image(value) // bytes, o un `path` da Typst 0.15
}

/// Porta il parametro `partner` del tema alla forma completa.
#let uniud-partner(value) = {
  if value == none { return none }
  let spec = if type(value) == dictionary { value } else { (logo: value) }
  for key in spec.keys() {
    assert(
      key in _partner-keys,
      message: "partner: chiave " + repr(key) + " sconosciuta; ammesse: "
        + _partner-keys.join(", "),
    )
  }
  assert("logo" in spec, message: "partner: manca `logo`, la versione a colori")
  let art = (:)
  for key in _partner-files {
    art.insert(key, _partner-art(key, spec.at(key, default: none)))
  }
  (..art, scale: spec.at("scale", default: 100%), rule: spec.at("rule", default: true))
}

// Quale versione va sul posto: `compact` ripiega sul logo intero, e un
// negativo mancante su quello a colori, da mettere sulla targhetta.
#let _partner-pick(partner, compact: false, dark: false) = {
  let (positive, negative) = (partner.logo, partner.negative)
  if compact {
    // Un compatto senza il suo negativo va sulla targhetta: il negativo del
    // logo intero sarebbe un disegno diverso.
    if partner.compact != none { (positive, negative) = (partner.compact, none) }
    if partner.compact-negative != none { negative = partner.compact-negative }
  }
  if dark and negative != none { (art: negative, plate: false) } else {
    (art: positive, plate: dark)
  }
}

// Il logo alto `height`, o meno se non sta in `max-width`. Si scala il
// contenuto invece di reimpostarne la larghezza, cosi' va bene qualunque
// `image(..)` e i file vettoriali restano tali. `block` e non `box`: i `box`
// passano dal controllo di larghezza del tema. Vuole un `context`.
#let _partner-fit(art, height, max-width, plate: false) = {
  let natural = measure(art)
  assert(
    natural.width > 0pt and natural.height > 0pt,
    message: "partner: il logo non ha dimensioni proprie; togliere le misure relative da image(..)",
  )
  let pad = if plate { height * 0.12 } else { 0pt }
  let k = calc.min(
    (height - 2 * pad) / natural.height,
    calc.max(0pt, max-width - 2 * pad) / natural.width,
  )
  let (w, h) = (natural.width * k, natural.height * k)
  let drawn = scale(
    x: k * 100%,
    y: k * 100%,
    origin: top + left,
    reflow: true,
    block(width: natural.width, height: natural.height, art),
  )
  (
    width: w + 2 * pad,
    height: h + 2 * pad,
    body: block(
      width: w + 2 * pad,
      height: h + 2 * pad,
      fill: if plate { uniud-white },
      radius: if plate { pad } else { 0pt },
      inset: pad,
      drawn,
    ),
  )
}

// Geometria dei loghi UniUD, in frazioni del file: `aspect` altezza su
// larghezza, `right` bordo destro del disegno (il PNG compatto ha un margine),
// `top` e `height` la fascia che spetta al partner. Per il logo esteso va dalle
// maiuscole di "UNIVERSITÀ" alla linea di base di "DI UDINE"; per il compatto
// e' tutto il disegno.
#let _full-box = (aspect: 402 / 1108, right: 1.0, top: 24 / 402, height: 292 / 402)
#let _compact-box = (aspect: 177 / 827, right: 798 / 827, top: 17 / 177, height: 141 / 177)

/// Logo UniUD largo `width` e, se c'e', il partner alla sua destra, il tutto
/// entro `max-width`. Vuole un `context`.
#let _logo-lockup(file, width, partner, max-width) = {
  if partner == none { return image(file, width: width) }
  let compact = file in (_compact-logo-blue, _compact-logo-white)
  let dark = file in (_compact-logo-white, _full-logo-white)
  let g = if compact { _compact-box } else { _full-box }
  let uniud-height = width * g.aspect
  let band = uniud-height * g.height
  let gap = band * (if compact { 0.36 } else { 0.22 })
  let rule = if partner.rule { band * 0.025 } else { 0pt }
  let rule-left = width * g.right + gap
  let logo-left = if partner.rule { rule-left + rule + gap } else { rule-left }
  let (art, plate) = _partner-pick(partner, compact: compact, dark: dark)
  let mark = _partner-fit(art, band * (partner.scale / 100%), max-width - logo-left, plate: plate)
  let top-edge = uniud-height * g.top
  block(width: logo-left + mark.width, height: uniud-height, {
    place(top + left, image(file, width: width))
    if partner.rule {
      place(top + left, dx: rule-left, dy: top-edge, rect(
        width: rule,
        height: band,
        fill: if dark { uniud-white } else { uniud-blue },
        stroke: none,
      ))
    }
    place(top + left, dx: logo-left, dy: top-edge + (band - mark.height) / 2, mark.body)
  })
}

// Carattere dei marchi composti tipograficamente (acronimo di dipartimento,
// wordmark del 'segue foglio'). Il manuale vuole Gotham, ma prescrive esso
// stesso Work Sans come sostituto d'ufficio (p. 045); chi ha Gotham installato
// passa `display-font: ("Gotham", "Work Sans")` al tema. Elencare qui Gotham
// per default farebbe emettere a Typst un avviso di font mancante a chiunque.
#let uniud-display-font = ("Work Sans",)

// Peso dei marchi composti. Il manuale vuole Gotham Bold sia per l'acronimo di
// dipartimento sia per il wordmark contratto UNI/UD; con Work Sans al posto di
// Gotham il peso corrispondente e' il SemiBold (manuale p. 045, dove Circular
// Bold diventa Work Sans SemiBold). Con Gotham installato si passa
// `display-font: ("Gotham", "Work Sans")` e `display-weight: "bold"`.
#let uniud-display-weight = "semibold"

// Syntax highlighting restricted to the corporate palette: blue for keywords,
// types and literals, 70 % black for strings, grey italic for comments.
#let _code-theme = "assets/uniud-code.tmTheme"

// -----------------------------------------------------------------------------
// Adattamento in larghezza
// -----------------------------------------------------------------------------

/// Riduce `body` quando, alla sua larghezza naturale, non entra nella regione
/// che lo ospita. Serve per i blocchi rigidi — diagrammi, tabelle, immagini,
/// codice — che Typst non manda a capo e che quindi escono dai margini invece
/// di adattarsi. Il controllo di overflow del tema misura solo l'altezza: la
/// slide "piena" la vede, la figura troppo larga no.
///
/// - limit: larghezza di riferimento per il pre-filtro, lunghezza o frazione
///   della pagina. Serve solo a non misurare ogni scatola in linea del
///   documento: la decisione vera la prende `layout`, sulla larghezza
///   effettiva della regione.
#let uniud-fit-width(body, limit: none) = context {
  let limit = if limit == none {
    page.width
  } else if type(limit) == ratio {
    limit * page.width
  } else { limit }
  let natural = measure(body)
  // Il pre-filtro resta fuori da `layout`: una `context` non spezza la riga,
  // `layout` si', e passarci ogni `box` in linea riscriverebbe i paragrafi.
  if natural.width <= limit + 0.25pt {
    body
  } else {
    layout(size => {
      let fitted = measure(width: size.width, body)
      // Se restringendo la regione il contenuto si allunga, va a capo da solo:
      // non c'e' niente da scalare, sta gia' facendo la cosa giusta.
      if (
        natural.width <= size.width + 0.25pt
          or fitted.height > natural.height + 0.25pt
          or natural.width == 0pt
      ) {
        body
      } else {
        let factor = size.width / natural.width
        std.scale(
          x: factor * 100%,
          y: factor * 100%,
          origin: top + left,
          reflow: true,
          body,
        )
      }
    })
  }
}

// -----------------------------------------------------------------------------
// Lingua
// -----------------------------------------------------------------------------
//
// Le poche diciture che il tema compone da se' — la numerazione della dispensa,
// il segnaposto delle attivita' interattive — seguono la lingua del documento.
// Senza `lang:` esplicito si segue `text.lang`, cioe' quello che il documento
// ha gia' impostato (l'inglese, se non lo cambia nessuno): il tema non deve
// imporre l'italiano a un mazzo scritto in inglese.

/// Diciture del tema, per lingua. Il tema le unisce a quelle passate da chi
/// scrive, quindi `strings: (en: (page-of: "of"))` ne cambia una sola.
#let uniud-strings = (
  it: (
    page-of: "di",
    interactive: [Attività interattiva — svolta in aula],
    wooclap-title: [Vota su Wooclap],
    wooclap-or-code: [o codice],
    wooclap-interactive: [Domanda Wooclap — si risponde in aula],
    run-output: [risultato],
    run-missing: [Da eseguire con `run-code.py`],
    run-empty: [Nessun output],
    run-changed-one: [riga modificata],
    run-changed: [righe modificate],
    run-total: [righe in tutto],
    run-rows: [righe],
  ),
  en: (
    page-of: "of",
    interactive: [Interactive activity — run live in class],
    wooclap-title: [Vote on Wooclap],
    wooclap-or-code: [or code],
    wooclap-interactive: [Wooclap question — answered live in class],
    run-output: [result],
    run-missing: [To be run with `run-code.py`],
    run-empty: [No output],
    run-changed-one: [row changed],
    run-changed: [rows changed],
    run-total: [rows in all],
    run-rows: [rows],
  ),
)

#let _strings-state = state("uniud-strings", (:))
#let _lang-state = state("uniud-lang", auto)

/// Registra lingua e diciture del documento. La chiamano i due temi.
#let uniud-set-strings(lang: auto, strings: (:)) = {
  _lang-state.update(lang)
  _strings-state.update(strings)
}

/// La dicitura `key` nella lingua del documento, con ripiego sull'inglese per
/// le lingue che il tema non conosce.
#let uniud-str(key) = context {
  let lang = _lang-state.final()
  let lang = if lang == auto { text.lang } else { lang }
  let custom = _strings-state.final()
  let table = (
    uniud-strings.at("en")
      + uniud-strings.at(lang, default: (:))
      + custom.at("all", default: (:))
      + custom.at(lang, default: (:))
  )
  table.at(key, default: [])
}

// -----------------------------------------------------------------------------
// Modalita' di compilazione
// -----------------------------------------------------------------------------

/// `true` quando la lezione si compila come dispensa A4
/// (`--input uniud-handout=a4`). Serve dove una slide conta sui passi —
/// evidenziazioni progressive, `alternatives` — che la dispensa riduce
/// all'ultimo: li' si puo' scrivere una versione pensata per la carta.
#let uniud-is-handout = sys.inputs.at("uniud-handout", default: none) == "a4"

// -----------------------------------------------------------------------------
// Callout
// -----------------------------------------------------------------------------

/// Gli stili di `callout`: "panel" filetto in testa e fondo tenue (default),
/// "rule" solo filetto ed etichetta, "header" etichetta su una testata piena.
#let uniud-callout-styles = ("panel", "rule", "header")

#let _callout-style = state("uniud-callout-style", "panel")

#let _check-callout-style(style) = assert(
  style in uniud-callout-styles,
  message: "callout: stile " + repr(style) + " sconosciuto; ammessi: "
    + uniud-callout-styles.map(repr).join(", "),
)

/// Registra lo stile predefinito dei callout. La chiamano i due temi.
#let uniud-set-callout-style(style) = {
  _check-callout-style(style)
  _callout-style.update(style)
}

// -----------------------------------------------------------------------------
// Wooclap
// -----------------------------------------------------------------------------

/// Il codice dell'evento Wooclap del corso, dichiarato una volta nel tema:
/// `#wooclap()` sulle slide non deve ripeterlo.
#let _wooclap-code = state("uniud-wooclap-code", none)

#let uniud-set-wooclap(code) = _wooclap-code.update(code)

/// L'indirizzo di partecipazione a un evento Wooclap.
#let wooclap-url(code) = "https://app.wooclap.com/" + code

// -----------------------------------------------------------------------------
// Codice eseguito
// -----------------------------------------------------------------------------

/// I risultati scritti da `scripts/run-code.py`, che `run-box` ritrova dal
/// codice. Si leggono sul posto e non con `final()`: una dispensa che concatena
/// piu' lezioni ha un file per ciascuna.
#let _run-results = state("uniud-run-results", (:))

#let uniud-set-run-results(results) = {
  assert(
    type(results) == dictionary,
    message: "uniud-touying: `run-results` vuole il contenuto del file, cioe'"
      + " `run-results: json(\"lezione.run.json\")`",
  )
  _run-results.update(results)
}
