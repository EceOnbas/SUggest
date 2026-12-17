# SUggest
SUggest is the go-to mobile app Sabancı students open when choosing courses. Today, course research is fragmented: official descriptions and syllabus live on separate sites, while student feedback on instructors, workload, and attendance is scattered across unorganized group chats. SUggest unifies basic course info with verified peer reviews and category-based average scores (difficulty, workload, instructor) in a single hub. By providing demographic insights—such as breakdowns by major and class year, along with popular course pairings—it gives students a clear, data-backed roadmap for planning their degree.

## 👥 Contributors

This project was developed by Group 3:

* **Beren Güler** - [GitHub Profile](https://github.com/beren-guler)
* **Nil Sözlü** - [GitHub Profile](https://github.com/nilsozlu)
* **Emine Sena Cesur** - [GitHub Profile](https://github.com/sena-cesur)
* **Ece Önbaş** - [GitHub Profile](https://github.com/EceOnbas)

## 🚀 Getting started

**Flutter version:** 3.47.x (stable channel), Dart 3.13.4. Check yours with `flutter --version`.

1. Install Flutter: <https://docs.flutter.dev/get-started/install>
2. Clone the repository and open its folder:

   ```bash
   git clone https://github.com/EceOnbas/SUggest.git
   cd SUggest
   ```

3. Download the packages:

   ```bash
   flutter pub get
   ```

4. Start an Android emulator or an iOS simulator, then run the app (it
   needs internet, because the data is in Firebase):

   ```bash
   flutter run
   ```

To run the tests:

```bash
flutter test
```

### Firebase

The app uses the Firebase project **`suggest-df765`** on the free Spark plan:
Firebase Authentication (email and password) and Cloud Firestore.

- The config files are already in the repository, so `flutter pub get` and
  `flutter run` are enough. They are not secret: they only name the project.
  - `lib/firebase_options.dart` (Android and iOS)
  - `android/app/google-services.json`
  - `firebase.json`
- To regenerate them (only when the Firebase apps change):

  ```bash
  npm install -g firebase-tools
  dart pub global activate flutterfire_cli
  firebase login
  flutterfire configure --project=suggest-df765 --platforms=android,ios
  ```

- `firestore.rules` holds the database security rules. They are published
  from the Firebase console (Firestore Database → Rules).
- Packages: `firebase_core`, `firebase_auth`, `cloud_firestore`, `provider`
  and `shared_preferences`.

### Signing in

Sign-in uses Firebase Authentication with email and password.

- **Create account** needs a real `@sabanciuniv.edu` address, because
  Firebase sends a verification link to it. The app opens only after the
  link is tapped and "I've verified" is pressed on "Check your inbox".
- **Test account:** its email and password are in the project report
  (`CS310_Group3_Step3.pdf`), not in this public repository.
- **Admin page:** a user is an admin when the `admins` collection in
  Firestore has a document whose id is their uid. Add one from the
  Firebase console (Firestore Database → `admins` → Add document).
- Students stay signed in after closing the app, and **Log out** is on
  My Profile.

### Firestore data

| Collection | What it holds |
| --- | --- |
| `users` | each student's username and profile: major, class year, courses taken, exchange; readable only by them |
| `profileDetails` | private full name, contact details and graduation, readable only by them |
| `handles` | usernames, so no two students share one |
| `courses` | the course catalog: codes, titles, credits, sections; anyone can read it |
| `reviews` | course reviews with their 1–5 scores; course ratings and "Who takes it" are worked out from them |
| `programPosts`, `programs` | Program posts and the programs they belong to |
| `exchangePosts`, `exchangeDestinations` | exchange posts and destinations |
| `admins` | uids of the admins |

When `courses` is empty, the first signed-in student's app uploads the
starter courses from `lib/data/mock_data.dart`, so a new Firebase project
needs no manual setup.

### Saved on the phone

These use **Shared Preferences**, so they are still there after the app is
closed and opened again. Each signed-in student has their own copy.

- Saved courses (the bookmark on the course page)
- Recent searches on the Courses tab
- The last map shown on the Exchange page (Erasmus or world)

## 🗂 Project structure

```
lib/
  main.dart, app.dart     app start, theme and routes
  core/
    theme/                colors, text styles, spacing (shared by every screen)
    widgets/              reusable widgets: buttons, inputs, chips, cards, sheet, dialog
    art/                  the sakura branch and the Onigiri mascot
    routes/               every route name in one place
  models/                 Course, Review, UserProfile
  data/                   fixed content: the starter courses, terms, majors, instructors
  services/               Firebase sign-in, the shared course catalog and the review repository
  features/
    auth/                 Welcome, Log in, Create account, Check your inbox, Forgot password
    profile_setup/        the four profile setup steps
    course/               course page: Overview, Sections, Reviews
    home/, community/, profile/, shell/   bottom bar tabs
    program/, exchange/   program posts, exchange map and posts
    admin/                admin page for removing reviews and posts
    dev/                  widget gallery (development only)
assets/
  fonts/                  Schibsted Grotesk (SIL Open Font License, see OFL.txt)
  images/                 Onigiri mascot (local images)
docs/images/              the Welcome photo, loaded over the network
test/                     widget and unit tests
firestore.rules           Firestore security rules
```

Shared state uses **Provider**. `lib/app.dart` provides the `AuthService`
(through `AuthScope`), `CourseCatalog`, `ReviewRepository`, `MyProfileStore` and
`ProgramPostStore` to every screen. Widgets never call Firebase directly: they
go through these classes.

## 🖼 Images and font

- **Local images:** the Onigiri mascot in `assets/images/`, shown with `Image.asset`.
- **Network image:** the campus photo on the Welcome screen, loaded with `Image.network`. Photo: Beren Güler, Sabancı University campus, March 2024. Without internet the screen shows the sakura branch instead.
- **Custom font:** Schibsted Grotesk, bundled in `assets/fonts/`.
