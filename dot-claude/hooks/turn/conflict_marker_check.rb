# frozen_string_literal: true

class ConflictMarkerCheck
  MARKER = /\A(?:(?:<{7}|\|{7}|>{7})(?: |\z)|={7}\z)/

  def report(changes)
    found = changes.map { |change| [change.path, change.added.grep(MARKER)] }
    found.reject! { |_path, markers| markers.empty? }
    message(found) if found.any?
  end

  private

  def message(found)
    <<~MESSAGE
      This turn left conflict markers:
      #{found.map { |path, markers| listing(path, markers) }.join("\n")}

      Finish resolving each conflict: keep the lines that belong and delete every marker line, including the ||||||| section of a diff3 conflict. If rerere recorded the bad resolution, drop it with `git rerere forget <path>`. Ignore a marker the file means to contain, such as one in test data.
    MESSAGE
  end

  def listing(path, markers)
    ["#{path}:", *markers.map { |marker| "  #{marker}" }].join("\n")
  end
end
