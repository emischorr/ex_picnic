defmodule Picnic.Schema.User do
  @moduledoc """
  Loose struct for the account profile. Unknown fields are ignored; the
  complete original payload is always available under `:raw`.
  """

  @behaviour Picnic.Schema

  defstruct [
    :user_id,
    :firstname,
    :lastname,
    :address,
    :contact_email,
    :phone,
    :customer_type,
    :household_details,
    :total_deliveries,
    :completed_deliveries,
    :raw
  ]

  @type t :: %__MODULE__{}

  @impl true
  def fields do
    %{
      user_id: :string,
      firstname: :string,
      lastname: :string,
      address: :map,
      contact_email: :string,
      phone: :string,
      customer_type: :string,
      household_details: :map,
      total_deliveries: :integer,
      completed_deliveries: :integer
    }
  end
end
