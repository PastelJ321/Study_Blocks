# Journey 2D 아트 출처와 제작 지시

도구는 **내장 ImageGen**이다. 별도 이미지 API 키나 외부 에셋 다운로드를 사용하지 않았다. 모든 최종 PNG는 `StudyBlocks/Assets.xcassets`에 포함된다. 차량 이미지는 4행 아틀라스의 각 영역을 SpriteKit 텍스처로 읽으며 원본 알파를 유지한다. 3D 메시·모델·타사 공식 로고·음악은 포함하지 않는다. 기존 MIT 라이선스 파일은 수정하지 않았다.

아래는 최종 에셋의 프롬프트 세트다. 공통 제약은 original premium hand-painted 2D gouache indie-game illustration, no 3D render, no people, text, logos or watermarks이며, 투명 레이어는 실제 알파 배경을 요청했다.

| 에셋 | 구도·용도 |
| --- | --- |
| JourneyTrains | 4행: 현대 특급 / 장두형 고속 / 일반 여객 / 증기기관차 |
| JourneyShips | 4행: 작은 요트 / 고전 범선 / 현대 여객선 / 대양 여객선 |
| JourneyHorizon | 이전 작업에서 제작한 산·호수·해안 파노라마 재사용 |
| JourneyCoast | 해안 도시·등대·섬·절벽 파노라마 |
| JourneyForest | 투명 숲·마을·간이역 중경 |
| JourneyOcean | 넓은 낮의 대양 |
| JourneyNight | 달빛·별빛 대양 |
| JourneyForward | 철길을 전방으로 보는 별도 그림 |
| JourneyModernWindow | 현대 객실 투명 창 프레임 |
| JourneyWindow | 고전 객실 투명 창 프레임 |
| JourneyPorthole | 소형 선박 선실의 타원형 창 |
| JourneyDeck | 대형 선박 갑판·난간·부속 구조 투명 전경 |
| JourneySmallDeck | 소형 요트·범선의 선수·돛대·로프 투명 전경 |

## 차량 아틀라스

**JourneyTrains**

> Production 2D sprite atlas for a native study travel game. FOUR separate original beautifully painted SIDE VIEW trains in FOUR EXACTLY EQUAL horizontal rows on a genuinely transparent background. Landscape 1536×1024; centers at y=12.5%, 37.5%, 62.5%, 87.5%; empty transparent separation; all faces point RIGHT. Each has a locomotive/nose and two connected cars, spanning 90% width. Modern ivory/forest-teal express with short sculpted nose, large blue windows, bogies and roof detail; distinctly elongated white/cobalt bullet train with sweeping blue stripe; nostalgic burnt-orange/cream passenger locomotive and regular windows; charcoal-green steam locomotive with brass boiler bands, chimney, red-brown driving wheels and vintage green coaches. No smoke, scenery or rails. Premium hand-painted gouache, crisp delicate contours, refined proportions and warm light; no flat clipart or toy shapes.

**JourneyShips**

> FOUR original ships in four equal horizontal rows on a genuinely transparent 1536×1024 atlas, bow pointing RIGHT with a little deck visible. Row 1: elegant ivory single-mast yacht with cream main sail and jib, teal trim, cockpit and ropes, 45% width. Row 2: dark walnut three-masted classic ship with six billowing ivory square sails, rigging and gold portholes, 65% width. Row 3: white/coral passenger ferry with three decks, panoramic windows, bridge, lifeboats, rails and one funnel, 85% width. Row 4: original Edwardian ocean liner with midnight-navy hull, cream decks, four ochre funnels, teak promenade, windows and lifeboats, 95% width. Distinct silhouettes, delicate gouache illustration, no sea, shadow backdrop, framing boxes, wake, official marks or Titanic replica.

## 풍경 레이어

**JourneyHorizon**는 2026-12-04 중단 작업의 원본 파노라마를 재사용했다. 당시 제작 지시는 녹색 능선·침엽수림·작은 해안 마을·청록빛 만·먼 푸른 산과 구름을 3:1 고급 회화로 구성하고 전경과 탈것·글자를 제외하는 것이었다.

**JourneyCoast**

> Production background painting for a 2D parallax travel game, extra-wide 3:1 panorama. Exquisite gouache/watercolor coastal landscape; upper60% airy pearly-blue sky and elongated peach clouds; lower40% turquoise bay, rolling green islands, distant lavender mountains, a warm small harbor town and lighthouse at left, white cliffs at right. Distant land details, sea horizon around y58%, open water across bottom quarter. Fine brushwork and layered atmosphere; tranquil teal, sage, warm ochre and dusty rose. No foreground objects, huge mountains, vehicles, people, text or UI.

**JourneyForest**

> Transparent midground layer for a 2D side-scrolling travel game, extra-wide3:1. Upper two thirds genuinely transparent; artwork occupies lower third only. Continuous undulating woodland of dark/sage conifers and deciduous trees, tiny cream rural station, terracotta roofs, warm cottages, meadow grasses and wildflowers. Fine airy branches and textured gouache foliage, not cones or circles; no sky rectangle, vehicles, rails or words. Transparent air above and gaps between trunks.

**JourneyOcean**

> Production 2D hand-painted gouache panorama, extra-wide3:1. Endless turquoise and deep-teal ocean with subtle foamy ripples across lower43%, open distant horizon, no land or ships. Upper57% expansive pale-blue sky, luminous cream/apricot wind-swept clouds, warm afternoon light and haze. Intricate fine brush texture, gentle horizontal depth, calm rich palette. Foreground water dark enough for an ivory ship silhouette; no digital-looking gradients or neon.

**JourneyNight**

> Breathtaking calm open ocean at blue hour and night, extra-wide3:1. Luminous sapphire/teal water across lower42%, long silver/gold moonlight reflection, distant horizon haze. Upper58% indigo/violet sky with slender peach evening clouds and delicate stars, small pale moon high at right. Refined gouache brushwork and tranquil atmospheric space, no foreground land, ships, vehicles or words. Consistent edge horizon height and compatible colors.

**JourneyForward**

> Full-screen landscape16:10 gouache painting looking forward along double rails through an alpine meadow, no train or cabin frame. Sleepers and polished rails converge at x50%, y53%; track fills bottom middle45%. Rich wildflower verges and fine grass/trees, a misty mountain valley and old stone railway bridge far ahead, cream clouds and blue sky above. Accurate 2D perspective, meticulous inviting detail, sage/teal/honey light, no geometric low poly.

## 실내 전경

**JourneyWindow**

> Transparent landscape16:10 foreground overlay for a cozy train-window study game. Central88% width and78% height is fully transparent, with no glass, scenery or reflections. Narrow hand-painted warm-wood rounded frame at screen edges, deep-teal cushioned seat corners, small sill along bottom10%, ceramic coffee cup and closed notebook at bottomright, brass latch and narrow cream curtains. Premium gouache and watercolor material detail, center view unobstructed, no big table.

**JourneyModernWindow**

> Transparent landscape16:10 overlay looking out of a contemporary train. Central88% width and80% height fully transparent. Narrow off-white satin-aluminum rounded bezel, slate-teal seat corners, small oak sill bottom8%, closed navy notebook and simple cream tea mug at bottomright. Minimal tailored modern interior, clean panoramic window, delicate painted material texture and warm light. No Victorian wood frame, curtains, people or letters.

**JourneyPorthole**

> Transparent landscape16:10 foreground for a small sailboat cabin. Large oval aperture occupying85% width and76% height; no sea, sky, reflections or fill inside. Walnut cabin wall at outeredges, brushed-brass oval rim and bolts, cream linen curtain at left, slatted shelf at bottom with closed atlas and ceramic cup at farleft. Exquisite gouache, delicate lines, warm crafted materials, genuinely transparent opening.

**JourneyDeck**

> Transparent landscape16:10 ship-deck foreground; upper75% fully transparent. Fine warm teak promenade occupies bottom18%, perspective plank seams lead to white ship railing nearbottom20%. Brass handrail, thin stanchions and subtle rigging at left, small cream deckhouse edge and blue window at extremeleft7%. Refined classic ocean-ship craftsmanship, detailed gouache texture and warm light; no ship silhouette, painted water, sky or people.

PNG 파일별 SHA-256·크기와 생성 도구 정보는 [manifest.json](manifest.json)에 기록한다. 검증용 렌더링 그림은 `build/Journey`에 생성하며 원화 파일을 수정하지 않는다.

## JourneySmallDeck · 소형 요트 갑판

Built-in ImageGen, transparent background.

> Use case: illustration-story. Asset type: transparent foreground layer for a native 2D painted travel game. Create one exquisite hand-painted small sailing yacht deck seen from seated passenger eye level looking FORWARD over its bow, wide 16:10 composition. This is a modest personal sailboat, not an ocean liner: a slim curved cream gunwale around a small triangular honey teak bow deck occupies only the lower 23 percent of the frame; delicate stainless lifelines arc to the bow, a slender wooden mast sits at the far left edge with a neatly furled ivory sail and fine taut ropes. A coiled rope, small brass cleat, subtle wood grain, lovingly painted fittings. Keep the upper center 75 percent genuinely TRANSPARENT for compositing an animated sea, horizon, and sky; all gaps between lifelines also transparent, NO painted water or land or sky. Painterly premium indie game illustration, warm paper texture and elegant linework, natural daylight, calm atmosphere, charming but precise nautical construction, no plastic 3D rendering. This needs to feel close to the water and intimate. No cabins or huge ship railings, no characters, no text, logo or watermark. Actual alpha transparency, not a checkerboard.
