# スライス3.61 報告書：飛空艇の気球型作り替えと港の乗り場拡張

BUILD_ID：`slice361-airship-design-20261203`

## 3.61a 船の絵（気球型）
- `godot/scripts/core/airship_art.gd` を全面描き直し。大型＝クリーム色の気球（青い帯＋金の翼の紋章）＋多層の船体＋後部上の城＋紋章入り尾翼＋プロペラ2基。小型＝専用デザイン（緑の帯＋金の紋章＋小さな船体＋尾翼＋プロペラ1基）。参考は airship-design-ref3.jpg（船首は飛行場面に合わせて右向き）。
- 前後スクショ：docs/slice361-shots/before・after。drive_slice344・352 ともに FAIL なし、validate PASS。

## 3.61b 港の乗り場拡張（セッション実施分）
- 地図を東へ広げて幅84に。乗り場は大型2・小型6。停まる船は学院の分だけ（大型1隻・小型3艇、イベント後は小型2艇）。既存の座標は不変。commit 0a6d7f1。

## 仕上げ（ポンポコ本体が実施）
- BUILD_ID を slice361-airship-design-20261203 に更新。
- 検証：validate PASS／drive_slice344 0 failure（出発・帰還の飛行場面含む）／drive_slice348 0 failure（イベント後の小型艇2艇・2年で3艇・守衛室の6号修理中を含む）。
- 最終スクショ：docs/slice361-shots/final/（port_all＝東へ広がった桟橋と乗り場、port_large＝停泊中の大型艇。気球の上部が画面に収まりきらないのは「港では収まりきらないくらい大きい」という千葉の指定どおり）。

## 申し送り
- 飛空艇の見え方の最終判定は千葉の実機確認待ち。
