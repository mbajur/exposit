import { application } from "indexpo/admin/controllers/application"
import { eagerLoadControllersFrom } from "@hotwired/stimulus-loading"
eagerLoadControllersFrom("indexpo/admin/controllers", application)
