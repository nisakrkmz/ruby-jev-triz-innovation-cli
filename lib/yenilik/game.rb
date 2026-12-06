# frozen_string_literal: true

module Yenilik
  # 4 adımlı akış: Niyet -> Problem -> Çelişki -> TRIZ çözümü -> Karne.
  # Her seçim adımında karar modeli ayrı bir thread'de paralel çalışır; kullanıcı
  # seçimini yaparken modelin cevabını görmez.
  class Game
    class InputClosed < StandardError; end

    def initialize(client:, input: $stdin, output: $stdout, color: false)
      @client = client
      @input = input
      @output = output
      @color = color
      @rounds = []
      @current = []
    end

    def run
      loop do
        @current = []
        @rounds << @current
        play_round
        break unless play_again?
      end
    rescue InputClosed
      @output.puts "\nGiriş sona erdi."
    ensure
      print_karne
    end

    private

    def play_round
      intent = ask_text("\nAdım 1 (Niyet): Yaşadığın yazılım mühendisliği problemi / niyetin nedir?\n" \
                        "  (örn. \"Uygulamam çok yavaş\" ya da \"AI ile günde 10.000 satır kod üretiyoruz, review darboğaz oldu\")")

      problem = choose_problem(intent)
      return if problem.nil?

      contradiction = choose_contradiction(intent, problem)
      return if contradiction.nil?

      choose_solution(intent, problem, contradiction)
    end

    def choose_problem(intent)
      id = step(
        title: "Adım 2 (Problem)",
        question: "Hangisi iyileştirmek istediğin asıl problem?",
        options: Catalog.with_none(Catalog.problems),
        state: { kullanici_niyeti: intent },
        instructions: "Kullanıcının anlattığı niyete en uygun yazılım mühendisliği problemi hangisi?"
      )
      return Catalog.problem(id) unless id == Catalog::NONE_ID

      @output.puts "Listede uygun problem yok, tur sonlandırıldı."
      nil
    end

    def choose_contradiction(intent, problem)
      id = step(
        title: "Adım 3a (Çelişki)",
        question: "Bu problemi çözerken NE BOZULUR / negatif etkilenir?",
        options: Catalog.with_none(problem.contradictions),
        state: { kullanici_niyeti: intent, secilen_problem: problem.label },
        instructions: "Bu problemi çözmeye çalışırken en olası olumsuz etki (çelişki) hangisi?"
      )
      return Catalog.contradiction(problem, id) unless id == Catalog::NONE_ID

      @output.puts "Listede uygun çelişki yok, tur sonlandırıldı."
      nil
    end

    def choose_solution(intent, problem, contradiction)
      step(
        title: "Adım 3b (Çözüm)",
        question: "Bu çelişkiyi aşmak için hangi TRIZ / mühendislik çözümünü seçersin?",
        options: Catalog.with_none(contradiction.solutions),
        state: { kullanici_niyeti: intent, secilen_problem: problem.label, celiski: contradiction.label },
        instructions: "Bu çelişkiyi, bir şeyi bozmadan aşmak için en uygun çözüm hangisi?"
      )
    end

    # Model thread'de paralel çalışır; kullanıcı seçerken sonuç gösterilmez.
    def step(title:, question:, options:, state:, instructions:)
      @output.puts "\n#{title}: #{question}"
      worker = Thread.new { @client.choose(state: state, instructions: instructions, options: options) }
      worker.report_on_exception = false

      user_choice = ask_choice(options)
      decision = await_decision(worker)
      @current << Scoring.score(
        step: title, user_choice: user_choice, decision: decision,
        labels: options.to_h { |option| [option.id, option.label] }
      )
      user_choice
    end

    def await_decision(worker)
      decision = worker.value
      @output.puts "   (model kararını verdi: #{decision.latency_ms} ms)"
      decision
    rescue DecisionError => e
      @output.puts "   (model yanıtı alınamadı: #{e.message})"
      nil
    end

    def ask_choice(options)
      options.each_with_index do |option, index|
        @output.puts format("  %d) %s%s", index + 1, option.label, triz_suffix(option))
        @output.puts "       #{option.hint}"
      end

      loop do
        @output.print "Seçimin (1-#{options.size}): "
        number = Integer(read_line.strip, exception: false)
        return options.fetch(number - 1).id if number&.between?(1, options.size)

        @output.puts "Geçersiz seçim."
      end
    end

    def triz_suffix(option) = option.respond_to?(:triz) ? " [TRIZ: #{option.triz}]" : ""

    def ask_text(prompt)
      @output.puts prompt
      loop do
        @output.print "> "
        text = read_line.strip
        return text unless text.empty?

        @output.puts "Boş bırakma, bir cümle yaz."
      end
    end

    def play_again?
      @output.print "\nBir tur daha (yeni senaryo)? (e/h): "
      @input.gets.to_s.strip.downcase.start_with?("e")
    end

    def read_line = @input.gets || raise(InputClosed)

    def print_karne
      rounds = @rounds.reject(&:empty?)
      @output.puts "\n#{Report.karne(rounds: rounds, color: @color)}" unless rounds.empty?
    end
  end
end
