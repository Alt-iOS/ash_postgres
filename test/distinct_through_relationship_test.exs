# SPDX-FileCopyrightText: 2019 ash_postgres contributors <https://github.com/ash-project/ash_postgres/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshPostgres.DistinctThroughRelationshipTest do
  @moduledoc false
  use AshPostgres.RepoCase, async: false
  alias AshPostgres.Test.{Author, Post}

  setup do
    for {name, posts} <- [{"ann", [{"x", 2}, {"y", 1}]}, {"bob", [{"z", 3}]}] do
      author =
        Author
        |> Ash.Changeset.for_create(:create, %{first_name: name})
        |> Ash.create!()

      for {title, score} <- posts do
        Post
        |> Ash.Changeset.for_create(:create, %{title: title, score: score, author_id: author.id})
        |> Ash.create!()
      end
    end

    :ok
  end

  test "a distinct on a calculation through a relationship led by its sort keeps one row each" do
    assert Post
           |> Ash.Query.distinct(:author_first_name_calc)
           |> Ash.Query.sort(author_first_name_calc: :asc, score: :asc)
           |> Ash.read!()
           |> Enum.map(&{&1.title, &1.score}) == [{"y", 1}, {"z", 3}]
  end

  test "a distinct on a calculation through a relationship sorted apart from it keeps the first row by the sort" do
    assert Post
           |> Ash.Query.distinct(:author_first_name_calc)
           |> Ash.Query.sort(score: :desc)
           |> Ash.read!()
           |> Enum.map(&{&1.title, &1.score}) == [{"z", 3}, {"x", 2}]
  end

  test "a keyset page after a distinct on a calculation through a relationship repeats no group" do
    query =
      Post
      |> Ash.Query.for_read(:keyset)
      |> Ash.Query.distinct(:author_first_name_calc)
      |> Ash.Query.sort(score: :asc)

    first = Ash.read!(query, page: [limit: 1])

    second =
      Ash.read!(query, page: [limit: 1, after: List.last(first.results).__metadata__.keyset])

    assert Enum.map(first.results ++ second.results, &{&1.title, &1.score}) == [
             {"y", 1},
             {"z", 3}
           ]

    refute second.more?
  end
end
