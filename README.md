# Study

An Omarchy shell plugin: habits, focus timer, and video-course roadmaps in one
bar widget.

- **Today** — habits with streaks, tagged tasks (`#tag`)
- **Timer** — animated dot-matrix hourglass: Focus / Break / Stopwatch,
  custom focus areas, completion notifications
- **Summary** — 20-week consistency heatmap plus Day / Week / Month totals
  with editable time entries
- **Library** — video courses from `~/Learning/courses` (local folders,
  YouTube/Vimeo via yt-dlp streaming + download), mpv resume with bookmarks,
  per-course tasks, links and files, roadmaps

Left-click opens the workspace, right-click toggles the timer,
middle-click resumes the last video.

## Install

```bash
# as an Omarchy plugin (recommended: keeps it updated with the repo)
git clone <repo-url> ~/.config/omarchy/plugins/unyxed.study
omarchy bar put unyxed.study --section right
```

Requires `mpv`, `ffprobe`, `yt-dlp`, `wl-copy`.

## Backend

`bin/study` is a small Python CLI (`lib/study`) that scans course folders,
probes durations, and keeps progress/state under `~/.config/study/` and
`~/.local/state/study/`. `mpv/study.lua` reports watch progress back so the
Summary heatmap stays in sync. Habits/tasks/timer data lives in
`~/.local/share/omarchy/study/data.json`.

## Layout

- `Service.qml` — long-lived data singleton
- `BarWidget.qml` / `HourglassVisual.qml` — bar button + animated hourglass
- `Panel.qml` + `Sidebar.qml` — workspace window
- `TodayView` / `TimerView` / `SummaryView` / `Heatmap` — daily pages
- `LibraryView` / `CourseView` / `LessonsTab` / `RoadmapView` … — courses
- `StudyEngine.qml` + `bin/study` — backend bridge

## License

MIT — see [LICENSE](LICENSE).
