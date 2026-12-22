// Second logo beside the UniUD one: cover, content, section, focus and quote
// slides, plus the letterhead when compiled as a handout.
//
// The partner's artwork in `assets/` is a made-up placeholder. `--input
// partner=..` picks which files are given, to try the fallbacks:
//
//   full    all four versions (default)
//   single  one colour logo, on a white plate over blue and black
//   none    the plain UniUD theme

#import "@preview/touying:0.7.4": *
#import "../uniud-theme.typ": *

#let color = image("assets/partner-color.svg")

#show: uniud-theme.with(
  style: sys.inputs.at("style", default: "02"),
  aspect-ratio: sys.inputs.at("ratio", default: "16-9"),
  letterhead: (acronym: "DPIA", department: [Dipartimento Politecnico]),
  partner: (
    full: (
      logo: color,
      negative: image("assets/partner-white.svg"),
      compact: image("assets/partner-compact-color.svg"),
      compact-negative: image("assets/partner-compact-white.svg"),
    ),
    single: color,
    "none": none,
  ).at(sys.inputs.at("partner", default: "full")),
  config-info(
    title: [Una presentazione con un ente partner],
    author: [Prof. Mario Rossi],
    date: [Udine, 22 settembre 2023],
    institution: [Università degli Studi di Udine],
  ),
)

#title-slide()

= Prima sezione

== Il logo del partner segue quello UniUD

Il logo UniUD conserva misura e posizione; quello del partner gli sta accanto,
dopo un filetto.

#section-slide(title: [Fondo nero], variant: "black", number: "2")

#section-slide(title: [Fondo grigio], variant: "gray", number: "3")

#focus-slide[Una slide focus]

#quote-slide[Una citazione.]
