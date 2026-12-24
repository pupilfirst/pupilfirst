---
id: data_export_import
title: Exporting and Importing Data
sidebar_label: Exporting and Importing Data
---

This page lists the ways to get data out of, and into, a Pupilfirst LMS installation, and the file format that each one uses. The data exports use open, non-proprietary formats: OpenDocument Spreadsheet (`.ods`), CSV, JSON and plain-text SQL. Uploaded files come out in the format in which they were uploaded.

| What | How | Who | Format |
| --- | --- | --- | --- |
| Course structure and progress statistics | [Spreadsheet export](#spreadsheet-export) | School admin | ODS, CSV |
| Courses and their levels | [GraphQL API](#json-through-the-api) | School admin | JSON |
| Course content: lessons, quizzes, evaluation criteria | [Database export](#course-content-from-the-database) | Operator | CSV, SQL |
| Course content, with your own queries | [Reporting tool such as Metabase](#with-a-reporting-tool) | Operator | CSV, JSON |
| Uploaded files | [Copy of the file storage](#uploaded-files) | Operator | Original files |
| Complete installation | [Backup and restore](#importing) | Operator | SQL |

_Operator_ here means the person who runs the installation, and has access to its database and file storage.

## What the LMS stores

The LMS stores two kinds of data. The exports described on this page are marked with the kind that they contain.

| Kind | Examples | Database tables |
| --- | --- | --- |
| Curriculum | Courses, levels, target groups, targets, lesson content, assignments, quizzes, evaluation criteria, cohorts, calendars, course categories | `courses`, `levels`, `target_groups`, `targets`, `target_versions`, `content_blocks`, `assignments`, `quizzes`, `quiz_questions`, `answer_options`, `evaluation_criteria`, `assignments_evaluation_criteria`, `assignments_prerequisite_assignments`, `cohorts`, `calendars`, `calendar_events`, `calendar_cohorts`, `course_categories`, `courses_course_categories` |
| Personal, or possibly personal | Users, students, coaches, applicants, submissions and their grades, feedback, community posts, coach notes, user standings, issued certificates, the school's contact details and links | `users`, `students`, `faculty`, `applicants`, `timeline_events`, `timeline_event_grades`, `startup_feedback`, `posts`, `coach_notes`, `user_standings`, `issued_certificates`, `school_strings`, `school_links`, and others |

None of the curriculum tables has a column that refers to a user, so they hold no records of users. They do hold text written by course authors, such as descriptions, lesson content and calendar events, and such text can mention a person. Review an export before sharing it.

The `courses` and `cohorts` tables also include settings for integrations (`github_team_id`, `processing_url` and `discord_role_ids`); you may want to remove these before sharing an export.

## Spreadsheet export

School admins can export the data of a course as an OpenDocument Spreadsheet (`.ods`) from the _Exports_ page of the course. The steps and the contents of each sheet are described in [Exporting Data](/users/exporting_data).

- The _Targets_ sheet has no records of students. It lists every live target in the course with its level, name, completion method and whether it is a milestone, along with the number of students who have submitted, the number of submissions pending review, and average grades.
- The _Students_, _Teams_, _Submissions_ and _User Standings_ sheets contain personal data.

To share only this sheet, open the file in a spreadsheet application such as LibreOffice Calc, and save the _Targets_ sheet on its own as `.ods` or `.csv`. In a course with very few students, check whether the counts and averages could point to an individual before sharing them.

## JSON through the API

The [GraphQL API](/developers/graphql) returns JSON, and a few of its queries can be used with an API token. The `courses` query returns the courses of a school along with their levels:

```graphql
query ExportCourses($after: String) {
  courses(first: 100, after: $after) {
    nodes {
      id
      name
      description
      levels {
        id
        name
        number
      }
    }
    pageInfo {
      hasNextPage
      endCursor
    }
  }
}
```

1. Generate an API token for a user who is a school admin. See [token-based authentication](/developers/graphql#token-based-authentication).
2. Send the query to the `/graphql` path of your school, with the token in the `Authorization` header.

   ```bash
   curl https://lms.example.org/graphql \
     -H "Authorization: Bearer $API_TOKEN" \
     -H "Content-Type: application/json" \
     -d '{"query":"query($after: String) { courses(first: 100, after: $after) { nodes { id name description levels { id name number } } pageInfo { hasNextPage endCursor } } }"}' \
     > courses.json
   ```

3. If `hasNextPage` is `true`, repeat the request with the value of `endCursor` as the `after` variable.

This query returns no records of users. The queries that accept an API token are `courses`, `submissions`, `userStandings` and `applicant`; the last three return personal data. Queries for lesson content do not accept API tokens at present; use the database export below for lesson content. Since the LMS is open source, an operator who needs more through the API can extend it.

## Course content from the database

Lesson content, quizzes and the rest of the curriculum are stored in the PostgreSQL database. An operator can export them with the tools that come with PostgreSQL. The commands below read the curriculum tables listed [above](#what-the-lms-stores), and expect `DATABASE_URL` to be set to the same value that the LMS uses. They cover every course of every school in the installation.

### As CSV

This writes one CSV file for each table into the current directory:

```bash
for table in courses levels target_groups targets target_versions content_blocks \
  assignments quizzes quiz_questions answer_options evaluation_criteria \
  assignments_evaluation_criteria assignments_prerequisite_assignments \
  cohorts calendars calendar_events calendar_cohorts \
  course_categories courses_course_categories; do
  psql "$DATABASE_URL" -c "\copy $table TO '$table.csv' WITH (FORMAT csv, HEADER)"
done
```

The text of a lesson is in the `content` column of `content_blocks.csv`, as JSON. For a block of the `markdown` type, the Markdown text is the value of its `markdown` key.

To export the current lesson content of a single course, use a query instead, replacing `1` with the ID of the course:

```bash
psql "$DATABASE_URL" -c "\copy (SELECT l.number AS level, tg.name AS target_group, t.id AS target_id, t.title, cb.sort_index, cb.block_type, cb.content FROM content_blocks cb JOIN target_versions tv ON tv.id = cb.target_version_id JOIN targets t ON t.id = tv.target_id JOIN target_groups tg ON tg.id = t.target_group_id JOIN levels l ON l.id = tg.level_id WHERE l.course_id = 1 AND tv.id = (SELECT id FROM target_versions WHERE target_id = t.id ORDER BY created_at DESC LIMIT 1) ORDER BY l.number, tg.sort_index, t.sort_index, cb.sort_index) TO 'course_lessons.csv' WITH (FORMAT csv, HEADER)"
```

### As plain-text SQL

This writes the same tables as a text file of `INSERT` statements:

```bash
pg_dump "$DATABASE_URL" --data-only --no-owner --column-inserts \
  --table=courses --table=levels --table=target_groups --table=targets \
  --table=target_versions --table=content_blocks --table=assignments \
  --table=quizzes --table=quiz_questions --table=answer_options \
  --table=evaluation_criteria --table=assignments_evaluation_criteria \
  --table=assignments_prerequisite_assignments --table=cohorts \
  --table=calendars --table=calendar_events --table=calendar_cohorts \
  --table=course_categories --table=courses_course_categories \
  > course_content.sql
```

`pg_dump` warns about circular foreign-key constraints among these tables. The warning is about loading the file into a database; the file itself is complete. It is meant for reading course content out, not for loading into another installation (see [Limits](#limits)). Do not use the `custom` format of `pg_dump` (`-Fc`) for sharing data; it is a binary format that only PostgreSQL's own tools can read.

### With a reporting tool

Since the data is in a standard PostgreSQL database, an operator can also connect a reporting tool to it, browse or query the data there, and download the results as CSV or JSON. [Metabase](https://www.metabase.com) is an open-source tool of this kind. Such a tool is separate software; it is not a part of the LMS.

Give the tool a database user of its own, which can only read. These statements, run by the owner of the database, create a user that can read the curriculum tables, of every school in the installation, and nothing else:

```sql
CREATE ROLE lms_reports LOGIN PASSWORD 'choose-a-password';
GRANT USAGE ON SCHEMA public TO lms_reports;
GRANT SELECT ON courses, levels, target_groups, targets, target_versions, content_blocks,
  assignments, quizzes, quiz_questions, answer_options, evaluation_criteria,
  assignments_evaluation_criteria, assignments_prerequisite_assignments,
  cohorts, calendars, calendar_events, calendar_cohorts,
  course_categories, courses_course_categories
  TO lms_reports;
```

To report on students or submissions as well, grant `SELECT` on those tables too; exports from the tool can then contain personal data.

## Uploaded files

Images, documents and other uploaded files are not in the database. They are kept in the [file storage](/developers/configuration#file-storage) of the installation, in the format in which they were uploaded.

- With S3 or S3-compatible storage, copy the contents of the bucket using any S3 client.
- With local disk storage, copy the `storage` directory of the application.

Files are stored under generated names. The `active_storage_blobs` table of the database holds the original file name of each (`filename`) against its stored name (`key`). The file storage also holds files uploaded by students and coaches, such as submissions and avatars, so a full copy of it contains personal data.

## Importing

**A complete installation.** An installation can be moved to another server, or restored, from a plain-text dump of its database and a copy of its file storage. This copies everything, including personal data.

```bash
pg_dump "$DATABASE_URL" --no-owner > backup.sql
```

Load the dump into a new, empty database, copy the uploaded files to the new file storage without renaming them, and point the new installation to both.

```bash
psql "$NEW_DATABASE_URL" < backup.sql
```

**Within an installation.** School admins can duplicate a course, with its levels, target groups and targets, using the [Clone Course](/users/courses#clone-course) option.

**Students.** School admins can add students to a course from a CSV file; see [Importing students in bulk](/users/students#importing-students-in-bulk). The `createStudents` mutation of the API does the same with JSON. Both of these import personal data.

## Limits

- There is no export or import of a single course between installations. The CSV and SQL exports of the curriculum tables are for reading course content out. Loading them into another installation is not supported: they do not include the records that link uploaded images and files to lessons, and they refer to a school by its ID.
- A full database dump contains personal data. The exports of the curriculum tables, the _Targets_ sheet and the `courses` query above contain no records of users, but text written by course authors should still be reviewed before it is shared.
