/// How many things a folder contains, at any depth: what would be lost by
/// deleting it. The folder itself is not counted.
///
/// unfinishedCourses: those still being prepared by the AI, or stopped by an
/// error and waiting for a new try. They are not in courses.
typedef SubjectContents = ({
  int subfolders,
  int courses,
  int cards,
  int unfinishedCourses,
});
