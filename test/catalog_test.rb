# frozen_string_literal: true

require_relative "test_helper"

class CatalogTest < Minitest::Test
  def test_five_problems_each_with_three_contradictions_and_three_solutions
    assert_equal 5, Yenilik::Catalog.problems.size

    Yenilik::Catalog.problems.each do |problem|
      assert_equal 3, problem.contradictions.size, problem.id
      problem.contradictions.each { |c| assert_equal 3, c.solutions.size, c.id }
    end
  end

  def test_ids_are_unique_symbols_and_never_collide_with_none
    ids = Yenilik::Catalog.problems.flat_map do |p|
      [p.id] + p.contradictions.flat_map { |c| [c.id] + c.solutions.map(&:id) }
    end

    assert(ids.all?(Symbol))
    assert_equal ids.size, ids.uniq.size
    refute_includes ids, Yenilik::Catalog::NONE_ID
  end

  def test_every_solution_names_a_triz_principle_and_has_a_hint
    solutions = Yenilik::Catalog.problems.flat_map { |p| p.contradictions.flat_map(&:solutions) }

    assert(solutions.all? { |s| !s.triz.to_s.empty? && !s.hint.to_s.empty? })
  end

  def test_lookup_uses_fetch_and_raises_on_unknown_id
    assert_equal :yavas_uygulama, Yenilik::Catalog.problem(:yavas_uygulama).id
    assert_raises(KeyError) { Yenilik::Catalog.problem(:yok_boyle_bir_sey) }
  end

  def test_with_none_appends_none_last
    options = Yenilik::Catalog.with_none(Yenilik::Catalog.problems)

    assert_equal Yenilik::Catalog::NONE_ID, options.last.id
    assert_equal 6, options.size
  end
end
