/// Dados dos estados do pacote Figma (mapa do Brasil) — usados no portal e no PDF do TAP.
library brazil_figma_map_data;

/// Tamanho lógico do “quadro” onde os estados são posicionados.
const double kBrazilFigmaLayoutVw = 1600;
const double kBrazilFigmaLayoutVh = 1800;

const double kBrazilFigmaMinLat = -33.75;
const double kBrazilFigmaMaxLat = 5.5;
const double kBrazilFigmaMinLon = -74.0;
const double kBrazilFigmaMaxLon = -34.0;

/// Fator de escala dos recortes Figma.
const double kBrazilFigmaPieceScale = 2.8;

class BrazilFigmaStateEntry {
  const BrazilFigmaStateEntry({
    required this.assetPath,
    required this.lat,
    required this.lon,
    required this.srcW,
    required this.srcH,
  });

  final String assetPath;
  final double lat;
  final double lon;
  final int srcW;
  final int srcH;

  int get area => srcW * srcH;

  bool get isMatoGrosso => assetPath.contains('BR-MT.png');
}

double brazilFigmaLonToX(double lon) =>
    (lon - kBrazilFigmaMinLon) / (kBrazilFigmaMaxLon - kBrazilFigmaMinLon) * kBrazilFigmaLayoutVw;

double brazilFigmaLatToY(double lat) =>
    (kBrazilFigmaMaxLat - lat) / (kBrazilFigmaMaxLat - kBrazilFigmaMinLat) * kBrazilFigmaLayoutVh;

/// Estados com caminhos literais (Flutter Web / asset bundle).
const List<BrazilFigmaStateEntry> kBrazilFigmaStates = [
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-AC.png',
    lat: -9.02,
    lon: -70.81,
    srcW: 246,
    srcH: 143,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-AL.png',
    lat: -9.66,
    lon: -36.66,
    srcW: 113,
    srcH: 69,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-AM.png',
    lat: -3.47,
    lon: -65.86,
    srcW: 561,
    srcH: 392,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-AP.png',
    lat: 1.41,
    lon: -51.77,
    srcW: 169,
    srcH: 189,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-BA.png',
    lat: -12.58,
    lon: -41.70,
    srcW: 302,
    srcH: 329,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-CE.png',
    lat: -5.20,
    lon: -39.53,
    srcW: 147,
    srcH: 174,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-ES.png',
    lat: -19.61,
    lon: -40.34,
    srcW: 86,
    srcH: 128,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-GO.png',
    lat: -15.98,
    lon: -49.86,
    srcW: 245,
    srcH: 243,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-MA.png',
    lat: -5.42,
    lon: -45.94,
    srcW: 233,
    srcH: 305,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-MG.png',
    lat: -18.10,
    lon: -44.38,
    srcW: 365,
    srcH: 300,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-MS.png',
    lat: -20.51,
    lon: -54.54,
    srcW: 242,
    srcH: 244,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-MT.png',
    lat: -12.64,
    lon: -55.42,
    srcW: 372,
    srcH: 357,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-PA.png',
    lat: -3.79,
    lon: -52.48,
    srcW: 419,
    srcH: 402,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-PB.png',
    lat: -7.28,
    lon: -36.72,
    srcW: 140,
    srcH: 87,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-PE.png',
    lat: -8.38,
    lon: -37.86,
    srcW: 222,
    srcH: 86,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-PI.png',
    lat: -7.72,
    lon: -42.18,
    srcW: 190,
    srcH: 271,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-PR.png',
    lat: -24.89,
    lon: -51.55,
    srcW: 220,
    srcH: 159,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-RJ.png',
    lat: -22.25,
    lon: -42.66,
    srcW: 138,
    srcH: 103,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-RN.png',
    lat: -5.81,
    lon: -36.59,
    srcW: 130,
    srcH: 84,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-RO.png',
    lat: -10.83,
    lon: -63.34,
    srcW: 234,
    srcH: 196,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-RR.png',
    lat: 2.82,
    lon: -60.67,
    srcW: 202,
    srcH: 224,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-RS.png',
    lat: -30.17,
    lon: -53.50,
    srcW: 263,
    srcH: 257,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-SC.png',
    lat: -27.45,
    lon: -50.95,
    srcW: 187,
    srcH: 135,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-SE.png',
    lat: -10.57,
    lon: -37.45,
    srcW: 74,
    srcH: 81,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-SP.png',
    lat: -22.19,
    lon: -46.40,
    srcW: 297,
    srcH: 203,
  ),
  BrazilFigmaStateEntry(
    assetPath: 'assets/world_map_figma_community/BR-TO.png',
    lat: -10.25,
    lon: -48.33,
    srcW: 172,
    srcH: 273,
  ),
];
