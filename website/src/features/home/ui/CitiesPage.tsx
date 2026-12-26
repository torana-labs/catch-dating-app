import {useNavigate} from "react-router";
import type {HomeCatalog} from "../model/homeTypes";
import {CitiesPageSections} from "./sections/citiesPageSections";
import {useCitiesPageController} from "../controllers/useCitiesPageController";

/** `/cities/`: every city the website lists, by country and status. */
export function CitiesPage({catalog}: {catalog: HomeCatalog}) {
  const navigate = useNavigate();
  const cities = useCitiesPageController(catalog, (href) => navigate(href));
  return <CitiesPageSections cities={cities} />;
}
