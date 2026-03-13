defmodule GameVault.Recommendations.QwenClient do
  @moduledoc """
  Client for Alibaba Model Studio Qwen API.
  Uses OpenAI-compatible endpoint for chat completions.
  """

  @base_url "https://dashscope-intl.aliyuncs.com/compatible-mode/v1"
  @model "qwen-plus"

  @system_prompt """
  You are a video game recommendation engine. You will receive a customer's
  purchase history as JSON. Respond ONLY with a JSON object: {"recommendations": [{"title": "...",
  "genre": "...", "reason": "..."}], "summary": "brief overall insight"}. No other text.
  """

  @doc """
  Sends purchase history to Qwen and returns parsed recommendations.

  ## Params

  - `purchase_history` - Map or list to be encoded as JSON (e.g. list of purchased games)

  ## Returns

  - `{:ok, %{recommendations: [...], summary: "..."}}` on success
  - `{:error, reason}` on failure

  ## Example

      QwenClient.recommend([%{title: "Elden Ring", genre: "RPG"}, ...])
  """
  def recommend(purchase_history) do
    api_key =
      Application.get_env(:game_vault, :dashscope_api_key) || System.get_env("DASHSCOPE_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      payload = Jason.encode!(purchase_history)

      case Req.post(
             "#{@base_url}/chat/completions",
             json: %{
               model: @model,
               messages: [
                 %{role: "system", content: @system_prompt},
                 %{role: "user", content: payload}
               ]
             },
             headers: [{"Authorization", "Bearer #{api_key}"}],
             connect_options: [timeout: 60_000],
             receive_timeout: 60_000
           ) do
        {:ok, %{status: 200, body: body}} ->
          parse_response(body)

        {:ok, %{status: status, body: body}} ->
          {:error, {:api_error, status, body}}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  defp parse_response(%{"choices" => [%{"message" => %{"content" => content}} | _]}) do
    content
    |> extract_json()
    |> case do
      {:ok, parsed} when is_map(parsed) ->
        recommendations = Map.get(parsed, "recommendations", parsed["recommendations"] || [])
        summary = Map.get(parsed, "summary", parsed["summary"] || "")

        {:ok,
         %{
           recommendations: recommendations,
           summary: summary
         }}

      {:error, _} ->
        {:error, :invalid_json_response}
    end
  end

  defp parse_response(_), do: {:error, :unexpected_response_format}

  defp extract_json(content) when is_binary(content) do
    # Qwen might wrap JSON in markdown code blocks
    content =
      content
      |> String.trim()
      |> String.replace(~r/^```(?:json)?\s*/m, "")
      |> String.replace(~r/\s*```$/m, "")

    Jason.decode(content)
  end
end
