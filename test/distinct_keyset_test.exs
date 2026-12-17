# SPDX-FileCopyrightText: 2019 ash_postgres contributors <https://github.com/ash-project/ash_postgres/graphs/contributors>
#
# SPDX-License-Identifier: MIT

defmodule AshPostgres.DistinctKeysetTest do
  @moduledoc false
  use AshPostgres.RepoCase, async: false
  alias AshPostgres.Test.Post

  setup do
    for {title, score} <- [{"a", 1}, {"a", 3}, {"b", 2}] do
      Post
      |> Ash.Changeset.for_create(:create, %{title: title, score: score})
      |> Ash.create!()
    end

    :ok
  end

  defp pages(query, page_opts \\ [limit: 1], acc \\ []) do
    page = Ash.read!(query, page: page_opts)
    acc = acc ++ Enum.map(page.results, &{&1.title, &1.score})

    if page.more? do
      pages(query, [limit: 1, after: List.last(page.results).__metadata__.keyset], acc)
    else
      acc
    end
  end

  test "a keyset page after a distinct whose sort leads with the distinct field repeats no group" do
    query =
      Post
      |> Ash.Query.for_read(:keyset)
      |> Ash.Query.distinct(:title)
      |> Ash.Query.sort(title: :asc, score: :asc)

    assert pages(query) == [{"a", 1}, {"b", 2}]
  end

  test "a keyset page after a distinct sorted apart from it repeats no group" do
    query =
      Post
      |> Ash.Query.for_read(:keyset)
      |> Ash.Query.distinct(:title)
      |> Ash.Query.distinct_sort(score: :asc)
      |> Ash.Query.sort(score: :asc)

    assert pages(query) == [{"a", 1}, {"b", 2}]
  end

  test "a keyset page after a distinct on a calculation sorted by a calculation repeats no group" do
    query =
      Post
      |> Ash.Query.for_read(:keyset)
      |> Ash.Query.distinct(:upper_title)
      |> Ash.Query.sort(upper_title: :asc, negative_score: :desc)

    assert pages(query) == [{"a", 1}, {"b", 2}]
  end

  test "a keyset page before keeps the records the distinct chose by the sort" do
    query =
      Post
      |> Ash.Query.for_read(:keyset)
      |> Ash.Query.distinct(:title)
      |> Ash.Query.sort(title: :asc, score: :asc)

    [_a, b] = Ash.read!(query, page: [limit: 2]).results
    before = Ash.read!(query, page: [limit: 2, before: b.__metadata__.keyset]).results

    assert Enum.map(before, &{&1.title, &1.score}) == [{"a", 1}]
  end

  test "a keyset page before a distinct sorted apart from it repeats no group" do
    query =
      Post
      |> Ash.Query.for_read(:keyset)
      |> Ash.Query.distinct(:title)
      |> Ash.Query.distinct_sort(score: :desc)
      |> Ash.Query.sort(score: :asc)

    [b, a] = Ash.read!(query, page: [limit: 2]).results
    before = Ash.read!(query, page: [limit: 2, before: a.__metadata__.keyset]).results

    assert {b.title, b.score} == {"b", 2}
    assert Enum.map(before, &{&1.title, &1.score}) == [{"b", 2}]
  end
end
