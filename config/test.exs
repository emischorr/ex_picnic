import Config

config :picnic,
  req_options: [
    plug: {Req.Test, Picnic.Stub},
    retry: false
  ]
