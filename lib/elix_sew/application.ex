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
