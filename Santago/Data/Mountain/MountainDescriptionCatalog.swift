import Foundation

enum MountainDescriptionCatalog {
    static func story(for mountain: Mountain) -> String {
        if let story = storyOverrides[mountain.id] {
            return story
        }

        let place = primaryPlace(from: mountain.address) ?? mountain.regionName ?? "대한민국"
        let elevation = mountain.elevationMeters.map { "해발 \($0)m의 " } ?? ""
        let peak = mountain.certificationPeakName ?? "정상"
        let highlight = highlights[mountain.id] ?? defaultHighlight(for: mountain)

        return "\(place)에 자리한 \(mountain.name)은 \(elevation)\(peak) 권역을 중심으로 \(highlight) 산이에요. 사진첩에 남은 능선과 계절의 표정을 산행 앨범으로 차분히 모아 볼 수 있어요."
    }

    static func sourceDescription(for mountain: Mountain) -> String {
        sourceReferences(for: mountain)
            .map(\.title)
            .joined(separator: " · ")
    }

    static func sourceReferences(for mountain: Mountain) -> [MountainSourceReference] {
        let seeds = sourceSeeds[mountain.id] ?? defaultSourceSeeds(for: mountain)

        return seeds.compactMap { seed in
            guard let url = URL(string: seed.urlString) else {
                return nil
            }

            return MountainSourceReference(title: seed.title, url: url)
        }
    }

    static func featurePoint(for mountain: Mountain) -> String {
        featurePoints[mountain.id]
            ?? mountain.primaryTrailName
            ?? mountain.certificationPeakName.map { "\($0) 인증 권역" }
            ?? "능선 산행"
    }

    private static func primaryPlace(from address: String?) -> String? {
        address?
            .split(separator: ",")
            .first
            .map(String.init)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    private static func defaultHighlight(for mountain: Mountain) -> String {
        let region = mountain.regionName ?? "지역"

        if mountain.isNationalPark {
            return "공원 권역의 숲길과 능선 풍경이 돋보이는"
        }

        switch region {
        case "서울", "경기", "인천", "부산", "대구", "울산":
            return "도심에서 접근하기 좋고 능선 조망을 즐기기 좋은"
        case "강원":
            return "높은 산세와 깊은 숲 분위기가 살아 있는"
        case "전남", "경남", "제주":
            return "남쪽 산 특유의 부드러운 숲빛과 조망이 어우러지는"
        case "전북", "충북", "충남", "경북":
            return "능선과 계곡, 지역의 산문화를 함께 만나는"
        default:
            return "산세와 자연 경관을 차분히 만나는"
        }
    }

    private static func defaultSourceSeeds(for mountain: Mountain) -> [SourceSeed] {
        [
            SourceSeed(
                title: "산림청 100대 명산",
                urlString: forest100URL
            )
        ]
    }

    private struct SourceSeed {
        let title: String
        let urlString: String
    }

    private static let forest100URL = "https://www.forest.go.kr/kfsweb/kfi/kfs/foreston/main/contents/FmmntSrch/selectFmmntSrchList.do?mntUnit=100"

    private static let featurePoints: [String: String] = [
        "gwanaksan": "연주대 · 서울 조망",
        "dobongsan": "화강암 봉우리 · 신선대 조망",
        "bukhansan": "성곽길 · 암릉 조망",
        "suraksan": "바위 능선 · 동북부 조망",
        "cheonggyesan": "숲길 · 매봉 조망",
        "geumjeongsan": "산성길 · 고당봉 조망",
        "biseulsan": "참꽃 군락 · 능선 조망",
        "manisan": "참성단 · 서해 조망",
        "mudeungsan": "주상절리 · 서석대 조망",
        "gyeryongsan": "자연성릉 · 사찰 문화",
        "sinbulsan": "억새 능선 · 영남알프스",
        "gajisan": "고산 능선 · 영남알프스",
        "yeoninsan": "숲길 · 봄 철쭉",
        "myeongjisan": "깊은 계곡 · 큰 산세",
        "hwaaksan": "경기 최고봉권 · 중봉 조망",
        "yumyeongsan": "숲길 · 계곡 산행",
        "unaksan": "암릉 · 동봉서봉 조망",
        "cheonmasan": "수도권 숲길 · 능선 산행",
        "soyosan": "의상대 · 단풍 암릉",
        "yongmunsan": "용문사 · 은행나무",
        "gamaksan-paju": "출렁다리 · 임진강 조망",
        "gamaksan-wonju": "바위산 · 백련사 계곡",
        "noinbong": "소금강 계곡 · 고산 능선",
        "dutasan": "무릉계곡 · 장쾌한 산세",
        "deokhangsan": "환선굴 · 백두대간 능선",
        "eungbongsan": "덕구계곡 · 동해 산세",
        "baekdeoksan": "깊은 숲 · 겨울 설경",
        "taehwasan-yeongwol": "남한강 조망 · 고씨굴 권역",
        "baegunsan-jeongseon": "동강 절벽 · 강 조망",
        "chiaksan": "사다리병창 · 비로봉",
        "bangtaesan": "원시림 · 깊은 계곡",
        "seoraksan": "고산 암릉 · 계곡 절경",
        "gariwangsan": "깊은 숲 · 넓은 산세",
        "obongsan-chuncheon": "소양호 조망 · 다섯 봉우리",
        "samaksan": "의암호 조망 · 용화봉 능선",
        "garisan": "암봉 · 홍천 숲길",
        "taebaeksan": "천제단 · 겨울 설경",
        "hambaeksan": "고산 능선 · 야생화",
        "odaesan": "비로봉 숲길 · 깊은 산세",
        "palbongsan-hongcheon": "홍천강 · 여덟 봉우리",
        "gyebangsan": "겨울 설경 · 고산 조망",
        "yonghwasan": "암릉 · 호수 조망",
        "cheonghwasan": "백두대간 · 조용한 능선",
        "chilbosan-goesan": "바위 지형 · 계곡 풍경",
        "doraksan": "월악산권 암릉 · 산세 조망",
        "minjujisan": "능선 산행 · 삼도봉",
        "cheontaesan": "영국사 · 암릉 산행",
        "geumsusan": "청풍호 조망 · 능선 산행",
        "woraksan": "영봉 암릉 · 충주호 조망",
        "daedunsan": "구름다리 · 암릉 절경",
        "gayasan-yesan": "내포 능선 · 사찰 문화",
        "gwangdeoksan": "완만한 숲길 · 능선 조망",
        "chilgapsan": "청양 숲길 · 완만한 능선",
        "oseosan": "서해 조망 · 억새 능선",
        "yongbongsan": "기암괴석 · 짧은 암릉",
        "seonunsan": "선운사 · 동백 숲",
        "moaksan": "금산사 · 전북 조망",
        "baraebong": "철쭉 능선 · 초원 풍경",
        "banyabong": "지리산 능선 · 넓은 조망",
        "deogyusan": "향적봉 · 겨울 설경",
        "byeonsan": "내변산 계곡 · 관음봉 조망",
        "baegamsan": "백양사 · 내장산 단풍",
        "jangansan": "긴 능선 · 억새 풍경",
        "naejangsan": "신선봉 · 단풍 산행",
        "gubongsan-jinan": "아홉 봉우리 · 구름다리",
        "maisan": "두 암봉 · 탑사 풍경",
        "unjangsan": "운장대 · 큰 산세",
        "deongnyongsan": "바위 능선 · 남도 조망",
        "palyeongsan": "여덟 봉우리 · 다도해 조망",
        "dongaksan": "도림사 계곡 · 섬진강 조망",
        "baegunsan-gwangyang": "섬진강 조망 · 큰 능선",
        "jogyesan": "송광사 · 선암사 숲길",
        "bulgapsan": "상사화 · 연실봉",
        "wolchulsan": "바위 산세 · 구름다리",
        "bangjangsan": "능선 조망 · 자연휴양림",
        "chukryeongsan-jangseong": "편백 숲 · 장성 산림",
        "cheongwansan": "억새 능선 · 다도해 조망",
        "duryunsan": "대흥사 · 남해 조망",
        "dalmasan": "바다 암릉 · 도솔암",
        "namsan-gyeongju": "불교 유적 · 낮은 능선",
        "geumosan": "현월봉 · 도선굴",
        "hwangaksan": "직지사 · 백두대간 능선",
        "juheulsan": "문경새재 · 영봉 산세",
        "joryeongsan": "문경새재 · 고갯길 능선",
        "daeyasan": "용추계곡 · 암릉",
        "cheongnyangsan": "장인봉 · 도립공원 절경",
        "songnisan": "법주사 · 천왕봉",
        "gubyeongsan": "아홉 봉우리 · 속리산 조망",
        "naeyeonsan": "보경사 · 12폭포",
        "sobaeksan": "철쭉 능선 · 초원 조망",
        "juwangsan": "기암 절벽 · 주왕계곡",
        "palgongsan": "사찰 문화 · 능선 조망",
        "jaeyaksan": "억새 평원 · 사자평",
        "jirisan": "장대한 능선 · 깊은 계곡",
        "cheonseongsan": "화엄벌 · 양산 능선",
        "hwawangsan": "억새 평원 · 화왕산성",
        "hwangseoksan": "산성길 · 암릉",
        "hwangmaesan": "철쭉 군락 · 고원 풍경",
        "gayasan": "해인사 · 암릉 조망",
        "hallasan": "백록담 · 고산 생태"
    ]

    private static let storyOverrides: [String: String] = [
        "palgongsan": "대구와 경북 여러 고을을 병풍처럼 감싸는 팔공산은 비로봉을 중심으로 능선과 사찰, 갓바위 이야기가 함께 쌓인 산이에요. 이름은 여덟 개의 큰 봉우리에서 왔다는 이야기와 여덟 고을에 걸쳐 있었다는 이야기가 함께 전해져요.",
        "juwangsan": "청송에 자리한 주왕산은 기암과 계곡이 병풍처럼 이어지는 산이에요. 옛 기록에는 주방산으로도 보이고, 바위 절벽이 둘러선 모습 때문에 석병산이라는 이름으로도 불렸어요.",
        "palyeongsan": "고흥 바다를 마주한 팔영산은 여덟 봉우리의 암릉과 다도해 조망이 또렷한 산이에요. 이름은 햇빛과 바다 위에 비친 여덟 봉우리의 그림자에서 왔다는 이야기가 전해져요.",
        "duryunsan": "해남 두륜산은 대흥사와 남해 조망, 부드럽게 둘러선 능선이 어우러지는 산이에요. 이름은 둥글게 사방을 감싼 산세와 둥근 머리처럼 보이는 모습에서 비롯됐다는 설명이 전해져요.",
        "unjangsan": "진안과 완주 사이에 솟은 운장산은 구름이 능선에 오래 머무는 깊은 산이에요. 이름은 산이 높아 늘 구름에 덮여 있다는 풀이가 전해져, 산행 사진에도 차분한 고산 분위기가 남아요.",
        "gariwangsan": "평창과 정선 사이에 자리한 가리왕산은 깊은 숲과 넓은 산세가 오래 이어지는 산이에요. 이름은 벼나 나무를 높게 쌓은 큰 가리처럼 보이는 모습에서 왔다는 이야기가 전해져요.",
        "biseulsan": "대구 달성에 자리한 비슬산은 봄 참꽃과 넓은 능선 풍경이 인상적인 산이에요. 옛 이름 포산은 숲이 산을 덮은 모습에서, 비슬산이라는 이름은 거문고를 닮은 바위와 산세에서 왔다는 이야기가 함께 전해져요.",
        "geumosan": "구미에 자리한 금오산은 현월봉과 도선굴, 도심 조망이 함께 남는 산이에요. 이름은 저녁노을 속 황금빛 까마귀를 보았다는 전설에서 비롯됐다고 전해져요.",
        "jirisan": "경남과 전남, 전북에 걸쳐 뻗은 지리산은 천왕봉과 깊은 능선이 장대하게 이어지는 산이에요. 이름은 산을 뜻하던 옛말 두래와 두류의 흐름, 그리고 머무는 이가 지혜로워진다는 이야기가 함께 전해져요.",
        "hallasan": "제주 한가운데 솟은 한라산은 백록담과 고산 생태가 선명한 산이에요. 이름은 은하수를 잡아당길 만큼 높다는 뜻으로 풀이되고, 분화구와 봉우리의 모습에서 여러 옛 이름도 함께 남아 있어요.",
        "naeyeonsan": "포항에 자리한 내연산은 보경사에서 이어지는 계곡과 폭포 길이 길게 남는 산이에요. 산행 기록에는 봉우리보다 물길과 숲길의 장면이 차곡차곡 쌓이는 편이에요.",
        "gayasan": "합천과 성주 사이에 자리한 가야산은 해인사와 암봉 능선이 함께 떠오르는 깊은 산이에요. 이름은 옛 대가야 지역을 대표하던 역사적 명칭에서 왔다는 설이 먼저 전해지고, 불교 성지와 연결해 보는 설도 함께 알려져 있어요.",
        "seoraksan": "속초와 양양, 인제, 고성에 걸쳐 솟은 설악산은 대청봉과 깊은 계곡, 흰 바위 능선이 계절마다 다른 표정을 남기는 산이에요. 오래도록 눈이 남고 암석이 눈처럼 희어 설악이라 불렸다는 기록이 전해져요.",
        "chiaksan": "원주와 횡성 사이의 치악산은 비로봉으로 이어지는 능선과 오래된 산사 길이 인상적인 산이에요. 옛 이름 적악산에서, 은혜 갚은 꿩 설화가 더해지며 치악산으로 불리게 되었다는 이야기가 원주 지역에 전해져요.",
        "banyabong": "지리산 주능선 곁에 우뚝한 반야봉은 노고단과 천왕봉 사이의 하늘빛을 넓게 품는 봉우리예요. 이름은 반야가 불도를 닦던 봉우리라는 전설에서 비롯됐다는 이야기가 널리 전해지고, 반야심경에서 이름을 따왔다는 설도 함께 남아 있어요.",
        "cheonghwasan": "괴산과 상주, 문경 사이에 놓인 청화산은 푸른 숲과 능선이 속리산권 풍경을 차분하게 이어 주는 산이에요. 멀리서 푸르고 빛나 보인다는 데서 청화산이라 불렀다는 설명이 전해지고, 이중환의 호와 택리지 기록도 이름의 배경으로 함께 이야기돼요.",
        "taehwasan-yeongwol": "영월과 단양의 경계에 자리한 태화산은 남한강 물길과 고씨굴, 옛 성터가 산행의 배경이 되는 산이에요. 옛 기록에는 대화산으로도 보이는데, 대와 태가 혼용되며 오늘의 태화산 이름으로 이어진 것으로 설명돼요.",
        "hwaaksan": "가평과 화천 사이에 솟은 화악산은 경기권에서 가장 높은 산줄기와 중봉 조망이 선명한 산이에요. 확인된 이름 유래는 아직 남기지 않고, 산세와 위치 중심으로 소개하는 편이 안전해요.",
        "dalmasan": "해남 끝자락의 달마산은 남해를 바라보는 암릉과 도솔암 풍경이 특별한 산이에요. 이름에는 달마대사와 얽힌 이야기가 전해지지만, 산행 앨범에서는 바다와 바위 능선이 먼저 기억에 남아요.",
        "bulgapsan": "영광과 함평 사이에 자리한 불갑산은 상사화와 연실봉 권역의 따뜻한 계절감이 돋보이는 산이에요. 불갑사와 불교 초전지 이야기가 산자락에 남아 있어, 산행 사진에도 사찰과 숲의 분위기가 함께 쌓여요."
    ]

    private static let sourceSeeds: [String: [SourceSeed]] = [
        "palgongsan": [
            SourceSeed(title: "한국민족문화대백과사전 - 팔공산", urlString: "https://encykorea.aks.ac.kr/Article/E0059697"),
            SourceSeed(title: "산림청 숲에On - 팔공산", urlString: "https://www.forest.go.kr/kfsweb/kfi/kfs/foreston/main/contents/ClbngManage/selectMntnInfoDetail.do?mn=AR02_02_05_01&orgId=fon&mntnId=20000651")
        ],
        "juwangsan": [
            SourceSeed(title: "한국민족문화대백과사전 - 주왕산", urlString: "https://encykorea.aks.ac.kr/Article/E0053367")
        ],
        "palyeongsan": [
            SourceSeed(title: "한국민족문화대백과사전 - 팔영산", urlString: "https://encykorea.aks.ac.kr/Article/E0059763")
        ],
        "duryunsan": [
            SourceSeed(title: "한국민족문화대백과사전 - 두륜산", urlString: "https://encykorea.aks.ac.kr/Article/E0016989")
        ],
        "unjangsan": [
            SourceSeed(title: "한국민족문화대백과사전 - 운장산", urlString: "https://encykorea.aks.ac.kr/Article/E0040360")
        ],
        "gariwangsan": [
            SourceSeed(title: "산림청 숲에On - 가리왕산", urlString: "https://www.forest.go.kr/kfsweb/kfi/kfs/foreston/main/contents/ClbngManage/selectMntnInfoDetail.do?mn=AR02_02_05_01&orgId=fon&mntnId=20000006")
        ],
        "biseulsan": [
            SourceSeed(title: "한국민족문화대백과사전 - 비슬산", urlString: "https://encykorea.aks.ac.kr/Article/E0025184")
        ],
        "geumosan": [
            SourceSeed(title: "한국민족문화대백과사전 - 금오산", urlString: "https://encykorea.aks.ac.kr/Article/E0007909")
        ],
        "jirisan": [
            SourceSeed(title: "한국민족문화대백과사전 - 지리산", urlString: "https://encykorea.aks.ac.kr/Article/E0054156")
        ],
        "hallasan": [
            SourceSeed(title: "한국민족문화대백과사전 - 한라산", urlString: "https://encykorea.aks.ac.kr/Article/E0061563")
        ],
        "naeyeonsan": [
            SourceSeed(title: "산림청 숲에On - 내연산", urlString: "https://www.forest.go.kr/kfsweb/kfi/kfs/foreston/main/contents/ClbngManage/selectMntnInfoDetail.do?mn=AR02_02_05_01&orgId=fon&mntnId=20000111")
        ],
        "gayasan": [
            SourceSeed(title: "한국민족문화대백과사전 - 가야산", urlString: "https://encykorea.aks.ac.kr/Article/E0000272")
        ],
        "seoraksan": [
            SourceSeed(title: "한국민족문화대백과사전 - 설악산", urlString: "https://encykorea.aks.ac.kr/Article/E0029053")
        ],
        "chiaksan": [
            SourceSeed(title: "원주시 문화관광 - 치악산 꿩 설화", urlString: "https://www.wonju.go.kr/www/contents.do?key=356")
        ],
        "banyabong": [
            SourceSeed(title: "디지털남원문화대전 - 반야봉", urlString: "https://namwon.grandculture.net/namwon/toc/GC00600047")
        ],
        "cheonghwasan": [
            SourceSeed(title: "디지털상주문화대전 - 청화산", urlString: "https://sangju.grandculture.net/sangju/toc/GC09100158")
        ],
        "taehwasan-yeongwol": [
            SourceSeed(title: "디지털영월문화대전 - 태화산", urlString: "https://yeongwol.grandculture.net/yeongwol/toc/GC08300146")
        ],
        "hwaaksan": [
            SourceSeed(title: "디지털가평문화대전 - 화악산", urlString: "https://gapyeong.grandculture.net/gapyeong/index/GC07900094?category=%EC%A7%80%EB%AA%85%2F%EA%B8%B0%EA%B4%80%EB%AA%85&depth=2&name=%EA%B0%80&page=2&search=%EA%B0%80%ED%8F%89")
        ],
        "dalmasan": [
            SourceSeed(title: "디지털해남문화대전 - 달마산", urlString: "https://haenam.grandculture.net/haenam/toc/GC07301297")
        ],
        "bulgapsan": [
            SourceSeed(title: "불교신문 - 불갑사와 불갑산", urlString: "https://www.ibulgyo.com/news/articleView.html?idxno=214083")
        ],
        "chilbosan-goesan": [
            SourceSeed(title: "KtourMap - 칠보산", urlString: "https://www.ktourmap.com/spotDetails.jsp?contentId=127837")
        ],
        "oseosan": [
            SourceSeed(title: "대한민국 구석구석 - 오서산", urlString: "https://korean.visitkorea.or.kr/detail/rem_detail.do?cotid=0e88b7e4-179d-44dc-81f0-4cf06e8ad266")
        ],
        "yongbongsan": [
            SourceSeed(title: "홍주일보 - 용봉산", urlString: "https://www.hjn24.com/news/articleView.html?idxno=102408")
        ],
        "joryeongsan": [
            SourceSeed(title: "한국민족문화대백과사전 - 조령", urlString: "https://encykorea.aks.ac.kr/Article/E0051707")
        ],
        "gwangdeoksan": [
            SourceSeed(title: "디지털천안문화대전 - 광덕산", urlString: "https://cheonan.grandculture.net/cheonan/toc/GC04500059")
        ],
        "baraebong": [
            SourceSeed(title: "YTN - 바래봉", urlString: "https://www.ytn.co.kr/_ln/0126_202005141443118840")
        ],
        "baegamsan": [
            SourceSeed(title: "문화체육관광부 연구자료 - 백암산", urlString: "https://mcst.go.kr/servlets/eduport/front/upload/UplDownloadFile?pFileName=%EC%A0%84%ED%86%B5%EB%AC%B8%ED%99%94%EC%84%B1%EC%A7%80+%EC%88%9C%EB%A1%80%EC%BD%94%EC%8A%A4+%EA%B0%9C%EB%B0%9C+%EC%97%B0%EA%B5%AC..pdf&pFlag=&pPath=0406000000&pRealName=04201111250002857073719.pdf")
        ],
        "gubongsan-jinan": [
            SourceSeed(title: "KtourMap - 구봉산", urlString: "https://www.ktourmap.com/spotDetails.jsp?contentId=127507")
        ],
        "dongaksan": [
            SourceSeed(title: "곡성군 문화관광 - 동악산", urlString: "https://www.gokseong.go.kr/tour/tourist/nature/screen_print.pdf?idx=63&mode=view&page=1")
        ],
        "namsan-gyeongju": [
            SourceSeed(title: "한국민족문화대백과사전 - 경주 남산 일원", urlString: "https://encykorea.aks.ac.kr/Article/E0002841")
        ],
        "hwawangsan": [
            SourceSeed(title: "매일신문 - 화왕산", urlString: "https://www.imaeil.com/page/view/2011100614023656567")
        ],
        "hwangseoksan": [
            SourceSeed(title: "함양군 문화관광 - 황석산", urlString: "https://www.hygn.go.kr/01289.web")
        ]
    ]

    private static let highlights: [String: String] = [
        "gwanaksan": "연주대와 바위 능선, 서울 조망이 선명한",
        "dobongsan": "화강암 봉우리와 신선대 조망이 강하게 남는",
        "bukhansan": "백운대와 북한산성, 도심 조망이 함께 펼쳐지는",
        "suraksan": "바위 능선과 서울 동북부 조망이 또렷한",
        "cheonggyesan": "완만한 숲길과 매봉 권역 조망이 편안한",
        "geumjeongsan": "고당봉과 금정산성 길이 이어지는",
        "biseulsan": "봄 참꽃과 넓은 능선 풍경이 인상적인",
        "manisan": "강화도 능선과 참성단 이야기가 남는",
        "mudeungsan": "입석대와 서석대의 주상절리 풍경이 독특한",
        "gyeryongsan": "관음봉 능선과 사찰 문화가 함께 흐르는",
        "sinbulsan": "영남알프스 억새 능선이 넓게 펼쳐지는",
        "gajisan": "영남알프스의 높은 산세와 깊은 숲을 만나는",
        "yeoninsan": "가평의 숲과 계곡, 봄 철쭉 분위기가 살아 있는",
        "myeongjisan": "깊은 계곡과 경기 북부의 큰 산세가 느껴지는",
        "hwaaksan": "경기 최고봉권의 높은 능선과 조망이 돋보이는",
        "yumyeongsan": "부드러운 숲길과 계곡 산행이 편안한",
        "unaksan": "바위 능선과 동봉·서봉 조망이 또렷한",
        "cheonmasan": "수도권에서 숲과 능선을 가볍게 만나는",
        "soyosan": "의상대 권역의 암릉과 단풍 풍경이 알려진",
        "yongmunsan": "용문사 은행나무와 큰 산세가 함께 기억되는",
        "gamaksan-paju": "출렁다리와 임진강 권역 조망이 어우러지는",
        "gamaksan-wonju": "강원 내륙의 조용한 능선 산행이 매력적인",
        "noinbong": "오대산 소금강 계곡과 고산 능선 분위기가 함께하는",
        "dutasan": "무릉계곡과 두타·청옥 산세가 장쾌한",
        "deokhangsan": "환선굴 권역과 백두대간 능선 분위기가 만나는",
        "eungbongsan": "덕구계곡과 동해안 산세가 이어지는",
        "baekdeoksan": "강원 내륙의 깊은 숲과 겨울 설경이 어울리는",
        "taehwasan-yeongwol": "영월과 단양 사이의 조용한 능선미가 살아 있는",
        "baegunsan-jeongseon": "동강 주변의 절벽과 강 조망이 인상적인",
        "chiaksan": "비로봉과 사다리병창 길로 기억되는",
        "bangtaesan": "원시림과 계곡이 깊게 남는",
        "seoraksan": "대청봉과 공룡능선, 설악 특유의 암릉미가 압도적인",
        "gariwangsan": "높은 숲과 넓은 산세가 깊게 이어지는",
        "obongsan-chuncheon": "소양호 조망과 다섯 봉우리 흐름이 선명한",
        "samaksan": "의암호 조망과 용화봉 능선이 어우러지는",
        "garisan": "홍천의 암봉과 숲길이 균형 있게 이어지는",
        "taebaeksan": "천제단과 겨울 설경으로 기억되는",
        "hambaeksan": "높은 고도와 탁 트인 능선, 계절 야생화가 돋보이는",
        "odaesan": "비로봉 숲길과 오대산의 깊은 산세가 차분한",
        "palbongsan-hongcheon": "홍천강을 따라 여덟 봉우리가 리듬감 있게 이어지는",
        "gyebangsan": "겨울 설경과 고산 능선 조망이 시원한",
        "yonghwasan": "춘천·화천 권역의 암릉과 호수 조망이 어우러지는",
        "cheonghwasan": "속리산권 백두대간 분위기와 조용한 능선이 살아 있는",
        "chilbosan-goesan": "괴산의 바위 지형과 계곡 풍경이 또렷한",
        "doraksan": "월악산권 암릉과 산세가 선명한",
        "minjujisan": "민주지산 능선과 삼도봉 산줄기가 이어지는",
        "cheontaesan": "영국사와 암릉 산행이 함께 남는",
        "geumsusan": "월악산권 능선과 청풍호 조망이 어우러지는",
        "woraksan": "영봉의 바위 산세와 충주호 조망이 강한",
        "daedunsan": "마천대와 구름다리, 암릉 풍경이 인상적인",
        "gayasan-yesan": "충남 내포 권역의 능선과 사찰 문화가 어우러지는",
        "gwangdeoksan": "천안·아산권 숲길과 완만한 능선 조망이 편안한",
        "chilgapsan": "청양의 숲길과 완만한 능선 흐름이 차분한",
        "oseosan": "서해 조망과 가을 억새 능선이 넓게 펼쳐지는",
        "yongbongsan": "낮지만 기암괴석과 짧은 암릉이 밀도 있는",
        "seonunsan": "선운사와 동백 숲, 수리봉 산세가 어우러지는",
        "moaksan": "금산사와 전북 내륙 조망이 함께 남는",
        "baraebong": "지리산 서북능선의 철쭉과 초원 분위기가 살아 있는",
        "banyabong": "지리산 깊은 능선과 넓은 조망이 장대한",
        "deogyusan": "향적봉과 겨울 설경, 덕유 능선이 이어지는",
        "byeonsan": "내변산 계곡과 관음봉 조망이 함께하는",
        "baegamsan": "백양사와 내장산권 단풍 분위기가 깊은",
        "jangansan": "장수의 긴 능선과 억새 풍경이 알려진",
        "naejangsan": "신선봉과 내장산 단풍이 강하게 남는",
        "gubongsan-jinan": "아홉 봉우리 암릉과 구름다리 풍경이 인상적인",
        "maisan": "두 암봉의 독특한 실루엣과 탑사 풍경이 특별한",
        "unjangsan": "운장대와 전북 내륙의 큰 산세가 돋보이는",
        "deongnyongsan": "남도의 길게 이어지는 바위 능선과 바다 조망이 어우러지는",
        "palyeongsan": "여덟 봉우리 암릉과 다도해 조망이 특별한",
        "dongaksan": "도림사 계곡과 섬진강 권역 조망이 함께하는",
        "baegunsan-gwangyang": "섬진강과 지리산을 마주하는 큰 능선이 시원한",
        "jogyesan": "송광사와 선암사 사이의 숲길 문화가 깊은",
        "bulgapsan": "상사화와 연실봉 권역의 따뜻한 계절감이 돋보이는",
        "wolchulsan": "천황봉의 바위 산세와 월출산 암릉미가 강렬한",
        "bangjangsan": "장성·고창 권역의 능선과 서남부 조망이 차분한",
        "chukryeongsan-jangseong": "편백 숲과 장성 산림 풍경이 편안한",
        "cheongwansan": "억새와 다도해 조망이 함께 펼쳐지는",
        "duryunsan": "대흥사와 남해 조망, 두륜산 능선이 어우러지는",
        "dalmasan": "남해를 바라보는 암릉과 도솔암 풍경이 특별한",
        "namsan-gyeongju": "경주 남산의 불교 유적과 낮은 능선이 촘촘한",
        "geumosan": "현월봉과 도선굴, 구미 도심 조망이 만나는",
        "hwangaksan": "직지사와 백두대간 능선 분위기가 이어지는",
        "juheulsan": "문경새재를 품은 영봉·주봉 산세가 깊은",
        "joryeongsan": "문경새재와 백두대간 고갯길 이야기가 함께 남는",
        "daeyasan": "용추계곡과 대야산 암릉이 선명한",
        "cheongnyangsan": "장인봉과 청량산 도립공원의 절경이 응축된",
        "songnisan": "천왕봉과 법주사 문화권이 함께하는",
        "gubyungsan": "아홉 봉우리 능선과 속리산권 조망이 이어지는",
        "naeyeonsan": "보경사 계곡과 폭포 길이 길게 남는",
        "sobaeksan": "비로봉 초원과 철쭉, 겨울 능선이 넓게 펼쳐지는",
        "juwangsan": "기암과 주왕계곡의 풍경이 또렷한",
        "palgongsan": "비로봉에서 이어지는 긴 능선과 사찰 문화가 깊은",
        "jaeyaksan": "영남알프스 억새와 사자평 풍경이 넓은",
        "jirisan": "천왕봉의 장대한 능선과 지리산의 깊이가 압도적인",
        "cheonseongsan": "양산권 능선과 화엄벌 습지 분위기가 어우러지는",
        "hwawangsan": "억새 평원과 화왕산성 풍경이 인상적인",
        "hwangseoksan": "성곽과 암릉, 함양 산세가 함께 남는",
        "hwangmaesan": "철쭉 군락과 넓은 고원 풍경이 화사한",
        "gayasan": "해인사와 팔만대장경, 가야산 암릉미가 함께 깊은",
        "hallasan": "백록담과 제주 고산 생태가 압도적인"
    ]
}
