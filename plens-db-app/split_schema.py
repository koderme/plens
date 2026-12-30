from __future__ import annotations

import re
from collections import defaultdict
from pathlib import Path


ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "src" / "main" / "resources" / "V1__init_schema.sql"
OUTPUT = ROOT / "src" / "main" / "resources" / "db" / "changelog" / "plens"

IDENTIFIER = r'(?:"[^"]+"|[A-Za-z_][\w$]*)(?:\.(?:"[^"]+"|[A-Za-z_][\w$]*))*'


def split_statements(sql: str) -> list[str]:
    statements = []
    start = 0
    index = 0
    quote = None
    dollar_quote = None
    block_comment_depth = 0

    while index < len(sql):
        if block_comment_depth:
            if sql.startswith("/*", index):
                block_comment_depth += 1
                index += 2
            elif sql.startswith("*/", index):
                block_comment_depth -= 1
                index += 2
            else:
                index += 1
            continue

        if dollar_quote:
            if sql.startswith(dollar_quote, index):
                index += len(dollar_quote)
                dollar_quote = None
            else:
                index += 1
            continue

        char = sql[index]
        if quote:
            if char == quote:
                if index + 1 < len(sql) and sql[index + 1] == quote:
                    index += 2
                    continue
                quote = None
            elif char == "\\" and quote == "'":
                index += 2
                continue
            index += 1
            continue

        if sql.startswith("--", index):
            newline = sql.find("\n", index + 2)
            index = len(sql) if newline == -1 else newline + 1
            continue
        if sql.startswith("/*", index):
            block_comment_depth = 1
            index += 2
            continue
        if char in ("'", '"'):
            quote = char
            index += 1
            continue
        if char == "$":
            match = re.match(r"\$(?:[A-Za-z_][\w$]*)?\$", sql[index:])
            if match:
                dollar_quote = match.group(0)
                index += len(dollar_quote)
                continue
        if char == ";":
            statement = sql[start:index + 1].strip()
            if statement:
                statements.append(statement)
            start = index + 1
        index += 1

    trailing = sql[start:].strip()
    if trailing:
        statements.append(trailing)
    if quote or dollar_quote or block_comment_depth:
        raise ValueError("Unterminated quoted string or comment in source SQL")
    return statements


def remove_leading_comments(statement: str) -> str:
    remaining = statement.lstrip()
    while remaining:
        if remaining.startswith("--"):
            newline = remaining.find("\n")
            if newline == -1:
                return ""
            remaining = remaining[newline + 1:].lstrip()
        elif remaining.startswith("/*"):
            end = remaining.find("*/", 2)
            if end == -1:
                raise ValueError("Unterminated block comment in SQL statement")
            remaining = remaining[end + 2:].lstrip()
        else:
            break
    return remaining


def clean_name(identifier: str) -> str:
    return identifier.split(".")[-1].strip('"').lower()


def statement_object(statement: str) -> tuple[str, str] | None:
    sql = remove_leading_comments(statement)
    patterns = (
        ("T", rf"CREATE\s+(?:TEMP(?:ORARY)?\s+)?TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?({IDENTIFIER})"),
        ("V", rf"CREATE\s+(?:OR\s+REPLACE\s+)?(?:TEMP(?:ORARY)?\s+)?VIEW\s+({IDENTIFIER})"),
        ("F", rf"CREATE\s+(?:OR\s+REPLACE\s+)?FUNCTION\s+({IDENTIFIER})"),
        ("P", rf"CREATE\s+(?:OR\s+REPLACE\s+)?PROCEDURE\s+({IDENTIFIER})"),
    )
    for kind, pattern in patterns:
        match = re.match(pattern, sql, re.IGNORECASE)
        if match:
            return kind, clean_name(match.group(1))
    return None


def related_table(statement: str) -> str | None:
    sql = remove_leading_comments(statement)
    match = re.match(
        rf"(?:CREATE\s+(?:UNIQUE\s+)?INDEX\s+{IDENTIFIER}\s+ON|"
        rf"CREATE\s+TRIGGER\s+{IDENTIFIER}.*?\s+ON|"
        rf"ALTER\s+TABLE\s+(?:ONLY\s+)?)(?:\s*)({IDENTIFIER})",
        sql,
        re.IGNORECASE | re.DOTALL,
    )
    if match:
        return clean_name(match.group(1))

    match = re.match(rf"INSERT\s+INTO\s+({IDENTIFIER})", sql, re.IGNORECASE)
    return clean_name(match.group(1)) if match else None


def main() -> None:
    if not SOURCE.is_file():
        raise FileNotFoundError(f"Schema source does not exist: {SOURCE}")

    statements = split_statements(SOURCE.read_text(encoding="utf-8"))
    objects: dict[tuple[str, str], list[str]] = defaultdict(list)
    object_order: list[tuple[str, str]] = []
    extensions = []

    for statement in statements:
        obj = statement_object(statement)
        if obj:
            if obj not in objects:
                object_order.append(obj)
            objects[obj].append(statement)
            continue

        sql = remove_leading_comments(statement)
        if re.match(r"CREATE\s+EXTENSION\b", sql, re.IGNORECASE):
            extensions.append(statement)
            continue

        sql = remove_leading_comments(statement)
        referenced_table = re.search(
            rf"ALTER\s+TABLE\b.*?\bREFERENCES\s+({IDENTIFIER})",
            sql,
            re.IGNORECASE | re.DOTALL,
        )
        table = clean_name(referenced_table.group(1)) if referenced_table else related_table(statement)
        if table:
            obj = ("T", table)
            if obj not in objects:
                raise ValueError(f"Statement references unknown table object: {table}")
            objects[obj].append(statement)
            continue

        raise ValueError(f"Could not assign SQL statement to an object:\n{statement[:200]}")

    table_objects = [obj for obj in object_order if obj[0] == "T"]
    if extensions:
        if not table_objects:
            raise ValueError("Cannot assign extension setup: source has no table objects")
        objects[table_objects[0]][0:0] = extensions

    counters = defaultdict(int)
    outputs = []
    for kind, name in object_order:
        counters[kind] += 1
        folder = {"T": "tables", "V": "views", "F": "functions", "P": "procedures"}[kind]
        filename = f"{counters[kind]:03}_{kind}_{name}.sql"
        content = "\n\n".join(objects[(kind, name)]) + "\n"
        outputs.append((OUTPUT / folder / filename, content))

    collisions = [path for path, _ in outputs if path.exists()]
    if collisions:
        paths = "\n".join(str(path) for path in collisions)
        raise FileExistsError(f"Refusing to overwrite existing split files:\n{paths}")

    for path, content in outputs:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(content, encoding="utf-8", newline="\n")

    print(f"Created {len(outputs)} object files under {OUTPUT}")


if __name__ == "__main__":
    main()
