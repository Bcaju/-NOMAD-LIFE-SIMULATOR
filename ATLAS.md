# Mongolia atlas

The offline atlas adapts the low-resolution data bundled in
[mongolmaps](https://github.com/temuulene/mongolmaps) (data-v1).
Administrative boundaries and codes are from the National Statistics Office of
Mongolia and OCHA, [COD-AB Mongolia](https://data.humdata.org/dataset/cod-ab-mng)
(19 October 2020), [CC BY-IGO 3.0](https://creativecommons.org/licenses/by/3.0/igo/).
Settlements are from [Wikidata](https://www.wikidata.org/) (CC0).
No endorsement is implied.

Province outlines are simplified exterior rings of the largest components.
Locations use longitude then latitude in degrees. The last flag marks an
approximate interior point for 9 capital districts and 5 soums without an
identified centre. The Maps button uses a name search for these locations,
and a coordinate search for the other 325. It sends the selected place only
when pressed. No Google tiles or imagery are bundled.

The separate playable projection compresses distances to roughly 1:160 at
47° N. Local terrain details, legacy roads, buildings and waypost designs are
fictional. GPS points to the selected location, not a surveyed driving route.

## Relief and transport

Terrain outside the original valley blends the legacy procedural terrain with
[the 1 km GLO-90 derivative](https://github.com/temuulene/mongolmaps/releases/tag/data-v1)
reprojected and reduced to 512 × 256 cells, 16 m elevation steps before scaling.
The source TIFF SHA-256 is 5ffcf0f7b78d6cd167ea88f44baa1cd4befa332c91c505285297db10711f41c3.

produced using Copernicus WorldDEM™-90 © DLR e.V. 2010-2014 and © Airbus Defence and Space GmbH 2014-2018 provided under COPERNICUS by the European Union and ESA; all rights reserved

Neither the licensor nor entities running Copernicus or supplying its data are liable
for the DEM. Redistribution requires passing these notices and obligations onward.
[WorldDEM-90 terms](https://dataspace.copernicus.eu/sites/default/files/media/files/2025-06/copernicus_contributing_mission_data_access_v2_cop_dem_licenses.pdf)

[Made with Natural Earth](https://www.naturalearthdata.com/). Public domain roads
(ne_10m_roads), major rivers and lakes (via mongolmaps) clipped to the simplified
country shape and rasterized to 4096 × 2048. Roads take precedence at crossings.
Water depth is simulated. The central corridor preserves existing roads and rivers.
These layers are generalized and unsuitable for real navigation.

## Simulated soum roads

The national map opens first. Ойрын зураг switches to the local map.
The light tan links are a minimum spanning tree over the 339 projected
atlas points, including approximate locations. These 338 links represent
gameplay connections, not real-world routes or verified paving. The game
uses the same segments for road markings, tyre contact and the map.
The original central valley keeps its terrain grade. Other approaches
blend into an interpolated grade between settlement elevations.
