import Config

config :ex_picnic,
  req_options: [
    plug: {Req.Test, Picnic.Stub},
    retry: false
  ]
