module ApplicationHelper
  def flash_class(type)
    case type.to_sym
    when :notice
      "bg-blue-100 text-blue-800 border border-blue-200"
    when :success
      "bg-green-100 text-green-800 border border-green-200"
    when :alert, :error
      "bg-red-100 text-red-800 border border-red-200"
    when :warning
      "bg-yellow-100 text-yellow-800 border border-yellow-200"
    else
      "bg-gray-100 text-gray-800 border border-gray-200"
    end
  end
end
