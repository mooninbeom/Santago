# Santago

사진첩 속 산행 사진을 자동으로 찾아 산별 앨범과 지도 컬렉션으로 정리하는 iOS 앱입니다.

![Swift](https://img.shields.io/badge/Swift-5.0-orange)
![iOS](https://img.shields.io/badge/iOS-17.0%2B-lightgrey)
![SwiftUI](https://img.shields.io/badge/UI-SwiftUI-blue)
![PhotoKit](https://img.shields.io/badge/Photos-PhotoKit-green)
![Naver Maps](https://img.shields.io/badge/Map-Naver%20Maps-03C75A)

## Overview

Santago는 사용자의 사진 보관함에서 촬영 날짜와 위치 메타데이터를 읽어, 산행으로 보이는 사진을 산별 앨범으로 묶어주는 앱입니다. 사진 원본은 서버로 보내지 않고 기기 안에서 분석하며, 등록된 산/국립공원 바운더리와 촬영 시점을 기준으로 같은 산행을 자동 정리합니다.

현재 프로젝트에는 109개 산 데이터, 산별/국립공원 바운더리, 일부 산행 코스 데이터, 네이버 지도 기반 앨범 지도, 사진 앱 앨범 내보내기, 보관/복원 흐름이 포함되어 있습니다.

## Screenshots

| 온보딩 | 앨범 대시보드 | 사진 지도 | 산별 컬렉션 |
| --- | --- | --- | --- |
| 스크린샷 1 | 스크린샷 2 | 스크린샷 3 | 스크린샷 4 |

## Features

### 자동 산행 앨범 생성

- PhotoKit으로 사진의 촬영 날짜와 위치 메타데이터를 읽습니다.
- 등록된 산별/국립공원 바운더리 안에서 촬영된 사진을 산행 후보로 분류합니다.
- 같은 산에서 가까운 시간대에 촬영된 사진을 하나의 산행 기록으로 묶습니다.
- 위치가 없는 사진, 바운더리 밖 사진, 보관 처리한 앨범은 별도 흐름으로 관리합니다.

### 산별 앨범과 지도

- 최근 산행, 산별 컬렉션, 전체 산행 앨범을 한 화면에서 탐색합니다.
- 네이버 지도 위에 사진 위치와 산/국립공원 바운더리를 함께 표시합니다.
- 산행 상세 화면에서 사진을 촬영 순서로 보고, 원본은 유지한 채 사진 앱 앨범으로 내보낼 수 있습니다.
- 필요 없는 앨범은 보관하고 나중에 다시 복원할 수 있습니다.

### 산 데이터와 컬렉션 경험

- 100개 주요 명산과 추가 산 데이터를 포함합니다.
- 국립공원 단위 바운더리와 산별 바운더리를 함께 사용합니다.
- 방문한 산, 앨범 수, 사진 수를 기반으로 컬렉션 진행 상태를 계산합니다.
- 일부 산에는 대표 코스와 산 소개 데이터가 연결되어 있습니다.

## Tech Stack

- SwiftUI: 앱 화면 구성
- PhotoKit: 사진 권한, 메타데이터, 이미지 로딩, 사진 앱 앨범 내보내기
- SwiftData: 산행 기록, 분석 요약, 보관 앨범, 후보 앨범 저장
- Naver Maps SDK: 산행 지도, 사진 지도, 바운더리 오버레이
- Firebase Core / Analytics / Crashlytics: 앱 설정, 분석, 크래시 리포팅
- UserNotifications: 앨범 준비 완료 알림
- Node.js: 로컬 바운더리 웹 에디터

## Architecture

프로젝트는 크게 `Domain`, `Data`, `Presentation`, `App` 계층으로 나뉩니다.

```text
Santago/
  App/                앱 진입점, Firebase/Naver Maps 초기화
  Domain/             엔티티, 유스케이스 인터페이스, 저장소 프로토콜
  Data/               PhotoKit, SwiftData, 앨범 생성, 산/코스/바운더리 로더
  Presentation/       SwiftUI 화면, ViewModel, 지도 브리지
  Resources/          mountains, boundaries, courses, privacy manifest
Tools/
  boundary-editor/    로컬 웹 기반 산/국립공원 바운더리 편집기
Research/             산 데이터와 코스 리서치 기록
BoundaryResearch/     바운더리 후보와 검수 산출물
```

앱의 핵심 흐름은 `PhotoLibraryServicing`으로 사진 메타데이터를 가져오고, `MountainMatchingService`와 `HikeGroupingService`가 산행 기록을 만든 뒤, `SwiftDataHikeRecordRepository`가 결과를 저장하는 구조입니다.

## Privacy

Santago는 사진 원본을 서버로 업로드하지 않습니다. 산행 앨범 생성을 위해 기기 안에서 사진의 촬영 날짜와 위치 메타데이터만 읽고, 현재 위치 권한은 사용하지 않습니다. Firebase는 앱 분석과 크래시 리포팅 용도로 연결되어 있습니다.

## Development Notes

- 시뮬레이터에서는 실제 사진 보관함 대신 `SimulatorPhotoLibraryService`가 샘플 산행 사진 메타데이터를 제공합니다.
- 앱 내부 바운더리 디버그 화면과 모바일 바운더리 에디터는 `DEBUG` 빌드에서만 컴파일됩니다.
- 실험적 점수제 앨범 후보 로직은 `Santago/Presentation/Experiment` 아래에 남겨져 있으며, 기본 앨범 추출 흐름과 분리되어 있습니다.

## Roadmap Ideas

- 더 많은 산별 바운더리와 코스 데이터 보강
- 앨범 후보 점수제 로직 재연결 및 실사용 검증
- 산 정보/도전 탭의 제품 흐름 재정리

