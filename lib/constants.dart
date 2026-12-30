/// Override with `--dart-define=API_URL=...`. On Android, `localhost` needs
/// `adb reverse tcp:8000 tcp:8000`.
const apiUrl = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://localhost:8000',
);

/// The backend refuses a mix with more.
const maxPicks = 5;

/// The ids are the backend's; [icon] is a file in `assets/icons3d/`.
const genres = [
  (id: 'african', label: 'African', icon: 'sun'),
  (id: 'hip-hop', label: 'Hip hop', icon: 'mic'),
  (id: 'r-and-b', label: 'R&B', icon: 'heart'),
  (id: 'pop', label: 'Pop', icon: 'star'),
  (id: 'rock', label: 'Rock', icon: 'flash'),
  (id: 'reggae', label: 'Reggae', icon: 'umbrella'),
  (id: 'jazz', label: 'Jazz', icon: 'glass'),
  (id: 'country', label: 'Country', icon: 'travel'),
  (id: 'blues', label: 'Blues', icon: 'moon'),
  (id: 'latin', label: 'Latin', icon: 'fire'),
];

/// The ids are the backend's.
const podcastTopics = [
  (id: 'all', label: 'Popular'),
  (id: 'news', label: 'News'),
  (id: 'comedy', label: 'Comedy'),
  (id: 'society', label: 'Society'),
  (id: 'business', label: 'Business'),
  (id: 'true-crime', label: 'True crime'),
  (id: 'sports', label: 'Sports'),
  (id: 'health', label: 'Health'),
  (id: 'religion', label: 'Religion'),
  (id: 'history', label: 'History'),
  (id: 'education', label: 'Education'),
  (id: 'technology', label: 'Technology'),
  (id: 'music', label: 'Music'),
];
