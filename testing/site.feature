Feature: The meeting server lets a host start a meeting, and a guest join it
  As the owner of the meeting server
  I want a host to start a meeting and a guest to join and write in it
  So that a build that came out broken is caught before anything else is tested

  # Placed by the workspace's testing setup as a starting point: it is yours to change.
  # The hosts are the builder's (--add-users): host and cohost. Each person joins in a browser of their own, with
  # the browser's fake camera and microphone.

  @critical
  Scenario: The start page opens a meeting
    Given I am on the meeting start page
    When I start the meeting "site-check" from the start page
    Then the meeting should be named "Site Check"

  Scenario: A host starts a meeting and a guest joins it
    Given I am the person "Hana"
    And I join the meeting "site-check" as the host "host" named "Hana"
    Then the participants pane should list "Hana" as a moderator
    When I switch to the person "Sam"
    And I join the meeting "site-check" as "Sam"
    Then I should be in the meeting
    And the meeting should have 2 participants
    When I send the chat message "Hello from Sam"
    And I switch to the person "Hana"
    And I open the chat
    Then the chat should show the message "Hello from Sam" from "Sam"

  Scenario: A guest waits in the lobby until a moderator admits the guest
    Given I am the person "Hana"
    And I join the meeting "site-check" as the host "host" named "Hana"
    When I turn on the lobby
    And I close the "Security Options" dialog
    And I switch to the person "Sam"
    And I join the meeting "site-check" as "Sam"
    Then I should be waiting in the lobby
    When I switch to the person "Hana"
    And I admit "Sam" from the lobby
    And I switch to the person "Sam"
    Then I should be in the meeting
