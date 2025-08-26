defmodule ElixSewWeb.StreamLive do
  use ElixSewWeb, :live_view

  alias Membrane.WebRTC.Live.Player

  @impl true
  def mount(_params, _session, socket) do
    signaling = Membrane.WebRTC.Signaling.new()

    socket = socket |> Player.attach(id: "player", signaling: signaling)

    if connected?(socket) do
      sink_id = ElixSew.Stitcher.Sew.add_webrtc_sink(signaling)
      socket = assign(socket, sink_id: sink_id)
      {:ok, socket}
    else
      {:ok, socket}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-5xl mx-auto p-6">
      <div class="mb-6">
        <h1 class="text-2xl font-semibold">Big Buck Bunny</h1>
      </div>
      <div id="player-wrapper" phx-hook="PlayerController" phx-update="ignore" class="rounded-box overflow-hidden bg-base-200">
        <Player.live_render socket={@socket} player_id={"player"} class="w-full h-auto aspect-video bg-black" />
      </div>
    </div>
    """
  end

  @impl true
  def handle_info({:DOWN, _mref, :process, pid, _reason}, %{assigns: %{pipeline_pid: pid}} = socket) do
    {:noreply, socket |> push_event("stop-player", %{id: "player"})}
  end

  def handle_info(_msg, socket), do: {:noreply, socket}

  @impl true
  def handle_event("replay", _params, socket) do
    signaling = Membrane.WebRTC.Signaling.new()
    # Replace sink
    if sink_id = socket.assigns[:sink_id], do: ElixSew.Stitcher.Sew.remove_webrtc_sink(sink_id)
    sink_id = ElixSew.Stitcher.Sew.add_webrtc_sink(signaling)

    {:noreply,
     socket
     |> assign(sink_id: sink_id, playing?: true)
     |> Player.attach(id: "player", signaling: signaling)}
  end

  @impl true
  def terminate(_reason, %{assigns: %{sink_id: sink_id}}) when not is_nil(sink_id) do
    ElixSew.Stitcher.Sew.remove_webrtc_sink(sink_id)
    :ok
  end

  def terminate(_reason, _socket), do: :ok
end
