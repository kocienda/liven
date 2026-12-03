// Check Transcription…: one prepared prompt sent in a movie's own conversation, as Make Cast for Script… is, which asks
// the assistant to read a script made from a take for the words the recognizer likely misheard. It proposes each fix
// with the words around it and why, changes nothing until the list is confirmed, and then makes each as an edit of
// the script. A fix that puts one word for one keeps the take's times, since the app reads it as a correction; one
// that adds or cuts words is timed between its heard neighbors, as typing it in the Script would be. It is offered
// only where the movie's words were heard from a take: an estimate from a script has nothing misheard in it.

import Foundation
import LivenKit

public enum TranscriptionCheck {
    public static let title = "Check Transcription…"

    /// Whether the command is offered for the movie at `scene`: its words were heard from a take and are not empty.
    public static func offered(scene: URL) -> Bool {
        ScriptEditing.heardWords(scene: scene) != nil
    }

    /// Said where the command is chosen for a movie whose words were not heard from a take.
    public static let refusal = "Check Transcription… reads a script made from a take, and this movie's words were not heard from one."

    /// The prepared prompt: the script's name and text, what to look for, the list asked for first and the stop, and
    /// how a confirmed fix is made so the take's times are kept. It ends with the sentence that chains it to the next
    /// rung.
    public static func prompt(script: String, named name: String) -> String {
        """
        Check the transcription of a script. This message holds the script and asks only for a list; the fixes come after I confirm it.

        The script is `\(name)`, beside the movie. Its words were heard from the movie's take by a speech recognizer, so some may be misheard: a word that sounds like the one spoken but makes no sense where it stands, a name or a term written as everyday words, two words run together or one split, a number written the wrong way, or a sentence broken in the wrong place. Read it and list each likely mistranscription, one line each: the words as written with a few words around them, what you think was said, and why. List only what you have a reason to doubt, and leave the speaker's own wording, grammar and false starts alone, since the script says what was spoken. Change nothing yet: answer with the list and stop.

        When I confirm the list, or confirm it with changes, make each fix as an edit of `\(name)` and of nothing else, one at a time, changing only the words of the fix and leaving every other line, heading and comment as it stands. Put one word for one wherever the fix allows it, since a fix that keeps the count keeps the take's times for its words; a fix that adds or cuts words is timed between its neighbors and marked for recording again. Never change the movie's own file or the words file: the app follows the script.

        The script:

        \(script.trimmingCharacters(in: .whitespacesAndNewlines))
        """ + "\n\n" + Rungs.chain
    }
}
