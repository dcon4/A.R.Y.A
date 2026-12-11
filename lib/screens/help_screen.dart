import 'package:arya/theme/app_theme.dart';
import 'package:flutter/material.dart';

// Shared text styles for the built-in help pages.
const _headingStyle = TextStyle(
  color: MyAppTheme.mainFontColor,
  fontSize: 18,
  fontWeight: FontWeight.bold,
  fontFamily: 'Cera Pro',
);

const _bodyStyle = TextStyle(
  color: Colors.white,
  fontSize: 15,
  fontFamily: 'Cera Pro',
  height: 1.4,
);

const _bulletStyle = TextStyle(
  color: Colors.white70,
  fontSize: 15,
  fontFamily: 'Cera Pro',
  height: 1.4,
);

const _linkStyle = TextStyle(
  color: MyAppTheme.mainFontColor,
  fontSize: 16,
  fontWeight: FontWeight.bold,
  fontFamily: 'Cera Pro',
);

// Helpers written for screen readers: each element is its own text block
// and section titles are marked as headers.
Widget _heading(String text) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 8),
      child: Semantics(
        header: true,
        child: Text(text, style: _headingStyle),
      ),
    );

Widget _body(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(text, style: _bodyStyle),
    );

Widget _bullet(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text('- $text', style: _bulletStyle),
    );

/// Built-in usage guide.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: MyAppTheme.mainFontColor),
          onPressed: () => Navigator.pop(context),
          tooltip: 'Back',
        ),
        title: const Text(
          "Help",
          style: TextStyle(
            color: MyAppTheme.mainFontColor,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cera Pro',
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _heading('Getting started'),
            _body('Tap the microphone button and speak. If wake word '
                'detection is on in Settings, you can also just say '
                '"hey rhasspy" to open the mic without touching the phone.'),
            _body('Ask anything in plain language, for example:'),
            _bullet('"what is the capital of Australia"'),
            _bullet('"write me a haiku about rain"'),
            _bullet('"explain how tide tables work"'),
            _body('ARYA answers out loud. To cut a long answer short - '
                'from a normal question or a local search - say "hey '
                'rhasspy", tap the microphone, or just start talking; '
                'she stops at once so you can ask a follow-up. The full '
                'reply is still saved with the conversation, so nothing '
                'is lost when you start a new conversation.'),

            _heading('Weather'),
            _body('Set your US ZIP code under Settings, Weather Settings. '
                'Then ask "what is the weather" or "forecast".'),

            _heading('Remembering facts'),
            _bullet('"remember I have two cats"'),
            _bullet('"remember that" to save your last statement'),
            _bullet('"what do you remember" to hear them back'),
            _bullet('"forget cats" to remove one'),
            _bullet('"clear my memories" to remove everything'),

            _heading('Web search and article reading'),
            _body('Say "search for ..." or "find ..." to start a web '
                'search. ARYA reads the result titles first.'),
            _bullet('Say or type a number, like "one", to open that '
                'result and hear the article'),
            _bullet('Say or type two numbers, like "2 5", to hear '
                'those two articles one after the other'),
            _bullet('"read all" (or type "r a") to hear every article '
                'in turn'),
            _bullet('"more results" for the next five results'),
            _bullet('"repeat" to start the current article again'),
            _bullet('"next" or "skip" while reading to move on'),
            _bullet('"new search" to start a different search'),
            _bullet('"cancel" to exit search mode'),
            _bullet('Typed shortcuts in the text box: "l s" starts a '
                'local search, "p s" a private search, "w s" a web '
                'search - you can add the question straight after, like '
                '"l s where is my passport"'),
            _bullet('Results come from your own SearXNG server if you '
                'chose that source in Settings, then from Exa when its '
                'key is saved, otherwise DuckDuckGo'),
            _bullet('The full results list, with descriptions and links, '
                'also appears on screen'),
            _bullet('Every search and every article you read is saved '
                'into the conversation transcript'),
            _body('If ARYA is reading and you want her to stop, just start '
                'talking.'),

            _heading('Local search'),
            _body('Ask questions about your own documents on this '
                'computer, over your home wifi. The Research Assistant '
                'must be running on the computer.'),
            _bullet('"local search" followed by your question, for '
                'example "local search where is my passport" - typing '
                'the same words works too'),
            _bullet('"ask my documents" works the same way'),
            _bullet('"local search" looks at your everyday documents and '
                'never searches the Internet - the answer itself may be '
                'written by a cloud model, which is fine for these '
                'folders'),
            _bullet('"private search" followed by your question looks '
                'only in your private folder and is always answered by '
                'the model on the computer - the question and the found '
                'passages never leave the PC, and ARYA says "Private '
                'search, answered locally" first'),
            _bullet('If you say only the command, ARYA asks what to '
                'search for and listens for your question'),
            _bullet('ARYA says the answer, then names where it was '
                'found'),
            _bullet('Ask a follow-up such as "what about his other '
                'books?" - after a search, the next three questions '
                'automatically continue as local searches without '
                'repeating the command, and ARYA understands "his" and '
                '"it"'),
            _bullet('Say "new conversation" to end the three free '
                'follow-ups sooner'),
            _body('Turn it on and set the computer address under '
                'Settings, Local Search.'),
            _bullet('Choose provider "Local model (this computer)" to '
                'have answers come from a model running on the PC itself '
                '- nothing is sent online, it is private by design. It '
                'is a little slower, and the computer must be on and the '
                'model loaded'),

            _heading('Conversations'),
            _bullet('Say "new conversation" by voice for the same effect '
                'as the new-conversation button - ARYA saves the chat, '
                'stops talking, and starts a fresh one'),
            _bullet('The new-conversation button interrupts any speech at '
                'once, even mid-sentence, and starts a fresh chat - the '
                'conversation text is still saved to your selected folder '
                'first, so nothing is lost'),
            _bullet('The save button exports the current conversation so '
                'you can share it'),
            _bullet('Every saved reply notes the provider, model, and '
                'routing category that produced it, so a shared '
                'transcript shows where each answer came from'),
            _bullet('The speaker icon on the last answer replays it, and '
                'saying "replay" does the same thing by voice'),
            _bullet('Second opinion: say "second opinion" (or "another '
                'opinion"), or tap the Second opinion button under an '
                'answer - ARYA re-asks the same question, with the same '
                'search results, to a different model you pick in '
                'Settings, and both answers stay in the same transcript'),

            _heading('Settings at a glance'),
            _bullet('Model: provider, API key, and default model'),
            _bullet('Model Routing: auto-route, a provider/model '
                'choice for coding, quick, creative, and reasoning '
                'questions, and the model used for second opinions'),
            _bullet('Smart Confirmation: confirm complex questions first '
                'and get balanced research answers'),
            _bullet('Weather Settings: your US ZIP code'),
            _bullet('Text to Speech: voice and speed'),
            _bullet('Processing Announcements: a filler line like '
                '"Processing" or "Thinking" every five seconds while a '
                'request is running, with an on/off switch'),
            _bullet('Brave Search: web results for research questions'),
            _bullet('Exa Search: web results for answers, plus article '
                'text in voice web search'),
            _bullet('Local Search: on or off, the computer address, '
                'and which provider and model to use'),
            _bullet('Memory: what ARYA stores about you'),
            _bullet('Wake Word: hands-free "hey rhasspy"'),
            _bullet('Settings Backup: export and import everything'),

            _heading('More topics'),
            Semantics(
              button: true,
              excludeSemantics: true,
              label: 'ARYA Model Routing. Double tap to open a detailed '
                  'guide to how ARYA chooses which model answers each '
                  'question.',
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const RoutingHelpScreen()),
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text('ARYA Model Routing', style: _linkStyle),
                      ),
                      const Icon(Icons.chevron_right,
                          color: MyAppTheme.mainFontColor),
                    ],
                  ),
                ),
              ),
            ),

            _heading('Works best with RemoteFix'),
            _body('ARYA is designed to work alongside RemoteFix, another '
                'app by the same developer. RemoteFix lets your standard '
                'Bluetooth headset buttons - play, pause, next, and '
                'previous - control Android notifications that do not '
                'normally respond to them.'),
            _body('ARYA shows a notification with controls for the '
                'microphone, a new conversation, Brave Search, '
                'Web Search, Second Opinion, switching '
                'providers, and pausing or resuming speech. With '
                'RemoteFix installed, your '
                'headset buttons can drive those controls, so '
                'you can run ARYA hands-free without touching '
                'the phone.'),
            _body('Switching providers only steps through '
                'providers you have actually saved an API key '
                'for, so you never land on one that cannot '
                'answer. If no keys are saved yet, ARYA says '
                'so instead of switching.'),
            _body('While speech is paused, ARYA stays quiet. Tap '
                'Resume Speech on the notification, or simply '
                'use the microphone again - the mic always '
                'wins - and ARYA picks up inside the sentence '
                'it stopped in instead of starting the answer '
                'over. If the phone\'s voice engine cannot '
                'report how far it had read, ARYA restarts at '
                'the top of the current paragraph instead. '
                'ARYA also pauses itself automatically whenever '
                'your phone rings or you are on a call, and '
                'picks up where it left off when the call ends.'),
            _body('RemoteFix repository: github.com/dcon4/RemoteFix'),

            _heading('If something goes wrong'),
            _body('If an answer fails - a busy model or a dropped '
                'connection - a Retry button appears under the answer. '
                'Tap it to send the same request again without '
                'repeating or retyping it.'),
            _body('If a provider is busy - it answers "too many '
                'requests" - ARYA switches to another provider you have '
                'saved a key for, trying free ones first. Nothing is '
                'needed from you: the answer ends with a short note '
                'naming the provider it switched to.'),
            _body('Tap the bug-report icon in the top bar and choose how '
                'to send the log file, such as email or messaging. '
                'Detailed logging is on by default, so the log shows '
                'exactly what happened.'),
            _body('If local search keeps saying the computer is not '
                'reachable although it is on, allow unrestricted battery '
                'for A.R.Y.A: Settings, Apps, A.R.Y.A, Battery, '
                'Unrestricted. Battery saving can cut network '
                'connections.'),

            _heading('About'),
            _body('A.R.Y.A - Adaptive Real-time Yielding Assistant. '
                'A voice assistant built with Flutter.'),
            _body('Original project by Abhishek Sharma: '
                'github.com/4bhisheksharma/A.R.Y.A. This app is an '
                'extended fork, built on that work with gratitude.'),
          ],
        ),
      ),
    );
  }
}

/// Detailed guide on how ARYA picks the provider and model for each
/// question. Content mirrors the model routing report.
class RoutingHelpScreen extends StatelessWidget {
  const RoutingHelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: MyAppTheme.mainFontColor),
          onPressed: () => Navigator.pop(context),
          tooltip: 'Back',
        ),
        title: const Text(
          "ARYA Model Routing",
          style: TextStyle(
            color: MyAppTheme.mainFontColor,
            fontSize: 22,
            fontWeight: FontWeight.bold,
            fontFamily: 'Cera Pro',
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: const Padding(
                padding: EdgeInsets.only(top: 12, bottom: 8),
                child: Text(
                  'ARYA MODEL ROUTING - HOW THE SETTINGS BEHAVE',
                  style: _headingStyle,
                ),
              ),
            ),

            _heading('What routing means'),
            _body('Every time a question reaches the AI, ARYA picks two '
                'things: which company or service answers (the provider, '
                'like OpenRouter or Groq), and which brain it uses (the '
                'model). The choice is written to the debug log as a line '
                'starting with "Route:". If a different provider answers '
                'instead - because the first one was busy - a "Served by" '
                'line shows what actually answered, and the saved '
                'conversation records the provider, model, and routing '
                'category behind every reply.'),
            _body('Routing settings live in two places in Settings: the '
                'Model section for your main provider and model choice, '
                'and the Model Routing section for the auto-route switch '
                'and its four category rows. The Smart Confirmation '
                'switch nearby is about checking the question before '
                'answering, not about picking a model.'),

            _heading('The main choice: provider and model'),
            _body('Your main Model section choice is the foundation. It '
                'is used for every question when auto-route is off (the '
                'default), and as the fallback for every question when '
                'auto-route is on.'),
            _bullet('Each provider has a built-in default model if you '
                'never choose one.'),
            _bullet('The model list is fetched live from the provider '
                'when your API key is saved, so it stays current.'),
            _bullet('"Free Models Only" filters the list you pick from; '
                'it does not change routing by itself.'),
            _bullet('Safety net: if the provider rejects a model because '
                'it was renamed or removed, ARYA switches to a working '
                'one, saves it, and carries on. If the dead model was '
                'free, ARYA prefers another free model, and only if none '
                'is left falls back to a paid one - telling you in the '
                'spoken answer that the new model uses paid credits. '
                'Category rows pointing at the dead model are repaired '
                'automatically too.'),
            _bullet('Rate limit: if a provider says "too many requests", '
                'ARYA automatically tries your other saved providers, '
                'free ones first, up to three attempts. It saves the one '
                'that worked - including any category rows that pointed '
                'at the busy provider - and the answer ends with a note '
                'naming the switch, plus a paid-credits warning if it '
                'had to use a paid model. ARYA also remembers the '
                'provider that refused it: it waits as long as that '
                'service asked before trying it again, and puts known-'
                'busy providers at the back of the queue. If every other '
                'service is unavailable it will still ask the busy one '
                'rather than stay silent.'),

            _heading('Auto-route'),
            _body('Auto-route sorts every question into one of four '
                'categories, checking in this fixed order: first Coding, '
                'then Quick, then Creative, and anything left over '
                'becomes Reasoning.'),
            _bullet('Coding: code, function, bug, python, api, compile, '
                'and similar programming words'),
            _bullet('Quick: what is, who is, when, where, how many, '
                'define, weather, time, temperature, capital, meaning, '
                'and similar short factual words'),
            _bullet('Creative: write, story, poem, describe, create, '
                'imagine, tell me about, essay, letter, email, and '
                'similar'),
            _bullet('Reasoning: the catch-all - why, explain, compare, '
                'analyze, and anything that matched none of the above'),
            _body('Because Coding is checked first, a mixed question '
                'goes to the earliest match: "write a python function" '
                'is Coding, not Creative.'),
            _body('The four category rows are live buttons. Tap a row, '
                'choose a provider (providers with no saved API key are '
                'marked so you do not pick a locked door), then choose a '
                'model. The row shows your pick, and the screen reader '
                'announces it. "Use my default model" resets the row to '
                'your main Model section choice.'),
            _body('Below the four categories sits the Second opinion '
                'row, and it works the same way: it picks the provider '
                'and model that re-answers your last question when you '
                'say "second opinion" or tap the Second opinion button. '
                'It is independent of Auto-route, so you can set it with '
                'Auto-route off. Until you choose a model the row shows '
                '"Not set".'),
            _body('With Auto-route on and a category configured, the log '
                '"Route:" line shows that category provider and model, '
                'so you can verify a routing choice by asking a matching '
                'question and reading the log. Weather, memory, and '
                'explicit web searches never reach routing - they are '
                'handled earlier by design.'),

            _heading('Smart Confirmation'),
            _body('Smart Confirmation does not pick a model. Research '
                'questions get a balanced answer presenting the accepted '
                'view and minority views, and complex or low-confidence '
                'questions trigger a spoken confirmation first so you can '
                'confirm or redirect instead of waiting for a long wrong '
                'answer. It is independent of Auto-route; both can be '
                'on.'),
            _bullet('Settings has a Research section with two editable '
                'boxes: what ARYA says to you when a research question is '
                'recognised, and the exact instructions sent to the AI to '
                'keep the answer balanced. Clear a box to return to the '
                'default text, and tap Save to apply'),

            _heading('Web search options'),
            _bullet('Brave Search: web results injected into the AI '
                'context when enabled with a key'),
            _bullet('Exa Search: web results injected into the AI '
                'context when enabled with a key, and clean article '
                'text for voice web search when a page cannot be '
                'fetched normally'),
            _bullet('Research questions only: when on, Brave or Exa is '
                'only called for research-type questions such as news '
                'or studies; everything else goes straight to your '
                'model'),
            _bullet('SearXNG: optional, runs on your own computer. '
                'ARYA asks it for web results and feeds them to the AI, '
                'just like Brave or Exa - no key, no cost. SearXNG runs '
                'first; Exa and Brave fill in when SearXNG is off or '
                'finds nothing'),
            _bullet('Web search on every request: appends OpenRouter\'s '
                ':online suffix, which costs extra credits even on free '
                'models'),
            _bullet('If SearXNG, Exa, or Brave actually found results, '
                'the :online suffix is skipped - they are alternatives, '
                'not stacked. If a source was asked but found nothing, '
                ':online can step in'),

            _heading('How search results reach the model'),
            _body('When a question goes to the AI, fresh web results '
                'can be looked up first and handed to the model with '
                'the question.'),
            _bullet('Your words are cleaned into a search query first - '
                'voice filler is stripped away, and a short follow-up '
                're-uses the topic from earlier in the conversation'),
            _bullet('Sources are tried in order and the first one that '
                'finds something wins: your own SearXNG server, then '
                'Exa Search, then Brave Search, then DuckDuckGo as a '
                'rescue when a configured source was asked but found '
                'nothing'),
            _bullet('Each source\'s "Research questions only" switch '
                'makes a classifier check the question first - everyday '
                'questions skip that source'),
            _bullet('The results become a numbered list of title, link '
                'and description, with instructions to use them to '
                'answer, cite the sources, say honestly when they do '
                'not contain the answer, and trust them over the '
                'model\'s training data about recent events'),
            _bullet('That list sits directly above your question in the '
                'prompt, after the personality rules, your saved '
                'memories and the conversation so far'),
            _bullet('If nothing was found, the model answers from its '
                'own knowledge, which can be out of date'),
            _body('This is separate from the spoken "web search" '
                'command: that path never touches the model. ARYA '
                'fetches the pages herself - asking Exa for the text '
                'first when its key is saved - reads them to you, and '
                'saves them to the conversation transcript.'),

            _heading('Quick reference'),
            _bullet('Provider and Model: the brain that answers, also the '
                'fallback'),
            _bullet('Free Models Only: filters the model list you pick '
                'from'),
            _bullet('Rank models: the trophy button beside the model '
                'list builds a spoken-friendly report that ranks your '
                'free models from best to worst, and can put the top '
                'model to work'),
            _bullet('Auto-route: sorts questions into four categories'),
            _bullet('Four category rows: tap to pick the provider and '
                'model per category'),
            _bullet('Smart Confirmation: confirmation and balanced '
                'research answers'),
            _bullet('Brave Search: web results for research questions'),
            _bullet('Exa Search: web results and article text for voice '
                'web search'),
            _bullet('SearXNG: your own computer\'s search results, '
                'optional and free'),
            _bullet('Web search on every request: OpenRouter :online '
                'suffix, extra credits'),

            _heading('If something seems wrong'),
            _bullet('Check the log "Route:" line for the planned choice, '
                'and the "Served by" line for what actually answered when '
                'they differ'),
            _bullet('If you heard "ARYA switched to ..." the main '
                'provider was rate limited and another saved provider '
                'answered instead'),
            _bullet('If a model was replaced behind your back, the log '
                'says "Saved recovered model ..." or "Repaired routing '
                'model ..."'),
            _bullet('If you heard a note about a retired free model and '
                'paid credits, ARYA is telling you it had to leave the '
                'free tier'),
          ],
        ),
      ),
    );
  }
}
