package developer.editors.converter;

/** On-disk formats the converter can read and write. */
enum ConvFormat
{
	FVSlice;
	FCNE;
	FPE;
	/** Two Psych charts (main + "-other") merged into one, not a real format. */
	FImpostor;
}
