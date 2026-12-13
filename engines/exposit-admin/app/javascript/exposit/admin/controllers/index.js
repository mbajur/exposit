import { application } from "exposit/admin/controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
eagerLoadControllersFrom("exposit/admin/controllers", application)
