defmodule ElixSew.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      ElixSewWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:elix_sew, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: ElixSew.PubSub},
      {ElixSew.Stitcher.Sew, [port: 5000]},
      Supervisor.child_spec({MuonTrap.Daemon, [
        "gst-launch-1.0",
        [
          "souphttpsrc", "location=http://62.131.207.209:8080/cam_1.cgi", "is-live=true", "do-timestamp=true", "!",
          "multipartdemux", "!",
          "jpegdec", "!", "videoconvert", "!",
          "x264enc", "tune=zerolatency", "speed-preset=ultrafast", "bitrate=2000", "bframes=0", "aud=true", "key-int-max=30", "!",
          "h264parse", "config-interval=1", "!",
          "video/x-h264,stream-format=byte-stream,alignment=au", "!",
          "rtph264pay", "pt=96", "!",
          "udpsink", "host=127.0.0.1", "port=5000"
        ],
        [stderr_to_stdout: true, log_output: :debug]
      ]}, id: :gstreamer_ingest, restart: :permanent),
      # Start a worker by calling: ElixSew.Worker.start_link(arg)
      # {ElixSew.Worker, arg},
      # Start to serve requests, typically the last entry
      ElixSewWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: ElixSew.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    ElixSewWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
