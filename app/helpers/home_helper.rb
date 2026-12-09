module HomeHelper
  # The landing's headline, a line each. The card a shared link to the site
  # shows reads it from here too, so a new headline changes both.
  TAGLINE = [ "Keep shipping.", "Openstage does the showing." ].freeze
  # What the sign-in asks, under the landing's and /recap's GitHub buttons.
  # GitHub's screen lists Openstage as a new app with few users, so the note
  # says so before the click.
  SIGN_IN_ASKS = "GitHub shows Openstage as a new app and shares only your email. Your public repos show up on your stage, " \
                 "and you can hide any of them. Private ones only if you add them. Never posts to your X or other accounts.".freeze
end
