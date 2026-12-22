"""Grafici matplotlib e seaborn nella corporate image UniUD.

    import uniud_mpl
    uniud_mpl.use()

Applica `uniud.mplstyle`, rende disponibile Work Sans e registra tre scale di
colore, che funzionano con `cmap=` in matplotlib e `palette=` in seaborn:

    "uniud"       una grandezza, dal chiaro al blu (la scala predefinita)
    "uniud_gray"  la stessa cosa in grigio, per il contesto
    "uniud_div"   due versi rispetto a uno zero: blu, grigio chiaro, nero

`run-code.py` lo chiama da solo prima dei blocchi Python di una lezione. Con
seaborn va chiamato *dopo* un eventuale `sns.set_theme()`, che azzera lo stile.
"""

import pathlib

BLUE = "#0000ff"
BLUE_TINT = "#8080ff"
GRAY = "#b3b6b7"
DARK_GRAY = "#4d4d4d"
BLACK = "#000000"
WHITE = "#ffffff"
PALETTE = [BLUE, BLACK, BLUE_TINT, GRAY]

HERE = pathlib.Path(__file__).resolve().parent
STYLE = HERE / "uniud.mplstyle"

_SCALES = {
    "uniud": ["#e6e6ff", BLUE],
    "uniud_gray": ["#eeeeee", DARK_GRAY],
    "uniud_div": [BLUE, "#eeeeee", BLACK],
}


def _font_dir():
    # Nel repository e nel progetto pronto i font stanno in `fonts/`, nel
    # pacchetto installato in `template/fonts/`.
    for folder in (HERE.parent / "fonts", HERE.parent / "template" / "fonts", HERE):
        if any(folder.glob("WorkSans*.ttf")):
            return folder
    return None


def _add_fonts():
    """Registra Work Sans in tondo, corsivo e neretto.

    matplotlib non legge gli assi dei font variabili: vedrebbe solo il peso
    predefinito, e i titoli non sarebbero mai in neretto. I pesi che servono si
    ricavano con fontTools, che matplotlib installa gia', e restano nella cache.
    """
    import matplotlib
    from matplotlib import font_manager

    folder = _font_dir()
    if folder is None:
        return
    cache = pathlib.Path(matplotlib.get_cachedir()) / "uniud-fonts"
    for source, style in (("WorkSans[wght].ttf", "Regular"), ("WorkSans-Italic[wght].ttf", "Italic")):
        path = folder / source
        if not path.is_file():
            continue
        for weight, name in ((400, style), (700, f"Bold {style}".replace(" Regular", ""))):
            target = cache / f"WorkSans-{name.replace(' ', '')}.ttf"
            if not target.is_file():
                _instance(path, weight, name, target)
            font_manager.fontManager.addfont(str(target))


def _instance(source, weight, name, target):
    from fontTools.ttLib import TTFont
    from fontTools.varLib import instancer

    font = instancer.instantiateVariableFont(TTFont(source), {"wght": weight})
    for record in list(font["name"].names):
        if record.nameID in (16, 17, 21, 22, 25):
            font["name"].removeNames(nameID=record.nameID)
    for record in font["name"].names:
        value = {1: "Work Sans", 2: name, 4: f"Work Sans {name}"}.get(record.nameID)
        if value:
            record.string = value
    font["OS/2"].usWeightClass = weight
    target.parent.mkdir(parents=True, exist_ok=True)
    # Su un file provvisorio: due lezioni possono partire insieme.
    partial = target.with_suffix(f".{id(font)}.tmp")
    font.save(partial)
    partial.replace(target)


def use():
    """Applica lo stile a tutti i grafici che seguono."""
    import matplotlib
    from matplotlib import pyplot as plt
    from matplotlib.colors import LinearSegmentedColormap

    for name, colors in _SCALES.items():
        scale = LinearSegmentedColormap.from_list(name, colors)
        for cmap in (scale, scale.reversed()):
            matplotlib.colormaps.register(cmap, force=True)
    try:
        _add_fonts()
    except Exception as e:  # senza Work Sans i grafici escono in Arial
        import warnings

        warnings.warn(f"uniud_mpl: Work Sans non disponibile ({e})")
    plt.style.use(str(STYLE))
    # Nel file di stile non possono stare: le scale esistono solo da qui in poi.
    plt.rcParams["image.cmap"] = "uniud"
    plt.rcParams.update({
        "mathtext.fontset": "custom",
        "mathtext.rm": "Work Sans",
        "mathtext.it": "Work Sans:italic",
        "mathtext.bf": "Work Sans:bold",
        "mathtext.fallback": "stixsans",
    })
