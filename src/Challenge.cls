Class Challenge Extends %RegisteredObject
{

ClassMethod Run() [ Language = python ]
{
    import math
    import ssl
    import urllib.request
    from pathlib import Path

    import pandas as pd

    base_url = "https://cdn.gea.esac.esa.int/Gaia/gdr3/Photometry/epoch_photometry"
    data_dir = Path("/home/irisowner/dev/data")
    output_file = Path("/home/irisowner/dev/output/results.csv")
    chunksize = 10000
    threshold = 100.0

    files = [
        "EpochPhotometry_000000-003111.csv.gz",
        "EpochPhotometry_003112-005263.csv.gz",
        "EpochPhotometry_005264-006601.csv.gz",
        "EpochPhotometry_006602-007952.csv.gz",
        "EpochPhotometry_007953-010234.csv.gz",
        "EpochPhotometry_010235-012597.csv.gz",
        "EpochPhotometry_012598-014045.csv.gz",
        "EpochPhotometry_014046-015369.csv.gz",
        "EpochPhotometry_015370-016240.csv.gz",
        "EpochPhotometry_016241-017018.csv.gz",
        "EpochPhotometry_017019-017658.csv.gz",
        "EpochPhotometry_017659-018028.csv.gz",
        "EpochPhotometry_018029-018472.csv.gz",
        "EpochPhotometry_018473-019161.csv.gz",
        "EpochPhotometry_019162-019657.csv.gz",
        "EpochPhotometry_019658-020091.csv.gz",
        "EpochPhotometry_020092-020493.csv.gz",
        "EpochPhotometry_020494-020747.csv.gz",
        "EpochPhotometry_020748-020984.csv.gz",
        "EpochPhotometry_020985-021233.csv.gz",
    ]

    output_columns = [
        "source_id",
        "bp_min_flux",
        "bp_max_flux",
        "rp_min_flux",
        "rp_max_flux",
        "percentage_change",
    ]

    def download_if_missing(file_name):
        data_dir.mkdir(exist_ok=True)
        path = data_dir / file_name
        if not path.exists():
            url = f"{base_url}/{file_name}"
            print(f"Downloading {url}")
            ssl_ctx = ssl.create_default_context()
            ssl_ctx.check_hostname = False
            ssl_ctx.verify_mode = ssl.CERT_NONE
            with urllib.request.urlopen(url, context=ssl_ctx) as response, open(path, "wb") as out_file:
                out_file.write(response.read())
        return path

    def valid_fluxes(raw_array):
        if raw_array is None:
            return []

        flux_values = []
        text = str(raw_array).removeprefix("[").removesuffix("]")
        for value in text.split(","):
            try:
                flux = float(value)
            except ValueError:
                continue

            if math.isfinite(flux) and flux > 0:
                flux_values.append(flux)

        return flux_values

    def flux_bounds(raw_array):
        flux_values = valid_fluxes(raw_array)
        if not flux_values:
            return None, None

        return min(flux_values), max(flux_values)

    def percentage_change(min_flux, max_flux):
        if min_flux is None or max_flux is None:
            return None

        return ((max_flux - min_flux) / min_flux) * 100

    def row_result(row):
        bp_min_flux, bp_max_flux = flux_bounds(row["bp_flux"])
        rp_min_flux, rp_max_flux = flux_bounds(row["rp_flux"])
        changes = [
            change
            for change in [
                percentage_change(bp_min_flux, bp_max_flux),
                percentage_change(rp_min_flux, rp_max_flux),
            ]
            if change is not None
        ]

        if not changes:
            return None

        biggest_change = max(changes)
        if biggest_change <= threshold:
            return None

        return {
            "source_id": row["source_id"],
            "bp_min_flux": bp_min_flux,
            "bp_max_flux": bp_max_flux,
            "rp_min_flux": rp_min_flux,
            "rp_max_flux": rp_max_flux,
            "percentage_change": biggest_change,
        }

    def process_file(path):
        print(f"Processing {path}")
        results = []
        chunks = pd.read_csv(
            path,
            compression="infer",
            comment="#",
            usecols=["source_id", "bp_flux", "rp_flux"],
            chunksize=chunksize,
        )
        for chunk in chunks:
            for row in chunk.to_dict("records"):
                result = row_result(row)
                if result is not None:
                    results.append(result)
        return results

    results = []

    for file_name in files:
        results.extend(process_file(download_if_missing(file_name)))

    output_file.parent.mkdir(parents=True, exist_ok=True)
    pd.DataFrame(results, columns=output_columns).to_csv(output_file, index=False)
    print(f"Wrote {len(results)} rows to {output_file}")
}

}
