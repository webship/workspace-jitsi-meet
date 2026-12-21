Feature: The Jitsi Meet plugin on the dashboard
  Once the plugin is activated and installed, the sites folders offer the Jitsi Meet builder, each
  AI folder lists the items of its kind the plugin ships, and the Plugins page lists the plugin
  with its steps.

  # Settings lists every plugin that was added; the package and what the plugin ships are on its own page.
  Scenario: Settings lists the plugin, and its own page names its package and what it ships
    Given I am on "/settings"
     Then I should see "Jitsi Meet"
     When I go to "/settings/plugin/jitsi-meet"
     Then I should see "@webship.co/workspace-jitsi-meet"
      And I should see "cmd-jitsi-meet-project.sh"
      And I should see "jitsi-meet-site-builder"

  Scenario: A sites folder offers the Jitsi Meet builder
    Given I am on "/dev"
     Then "option[value='cmd-jitsi-meet-project.sh']" should be attached

  # The AI folders are searched by name: with every plugin on, a folder lists more than one page of items.
  Scenario: The AI Agents folder lists the agents the plugin ships
    Given I am on "/ai-agents?q=jitsi-meet-"
     Then I should see "jitsi-meet-site-builder"
      And I should see "jitsi-meet-tester"

  Scenario: The AI Skills folder lists the skill the plugin ships
    Given I am on "/ai-skills?q=jitsi-meet-scenarios"
     Then I should see "jitsi-meet-scenarios"

  Scenario: The AI Commands folder lists the command the plugin ships
    Given I am on "/ai-commands?q=jitsi-meet-test"
     Then I should see "jitsi-meet-test"

  Scenario: The AI Prompts folder lists the prompts the plugin ships
    Given I am on "/ai-prompts?q=jitsi-meet-"
     Then I should see "jitsi-meet-build-and-test"
      And I should see "jitsi-meet-scenarios-for-an-area"
