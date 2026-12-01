using System.Data;
using System.Globalization;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.Data.SqlClient;

var builder = WebApplication.CreateBuilder(args.Where(a => a != "--bootstrap").ToArray());
builder.Services.AddAntiforgery(o => { o.Cookie.SecurePolicy = CookieSecurePolicy.Always; o.Cookie.SameSite = SameSiteMode.Strict; });
builder.WebHost.ConfigureKestrel(o => o.Limits.MaxRequestBodySize = 16384);
string Required(string key) => builder.Configuration[key] ?? throw new InvalidOperationException($"Missing setting: {key}");
string Connection(bool bootstrap = false) => new SqlConnectionStringBuilder {
    DataSource = Required("Sql:Server"), InitialCatalog = Required("Sql:Database"),
    UserID = bootstrap ? Required("Bootstrap:User") : "csl_app",
    Password = Required(bootstrap ? "Bootstrap:Password" : "Sql:Password"),
    Encrypt = SqlConnectionEncryptOption.Mandatory, TrustServerCertificate = false,
    ConnectTimeout = 5, ConnectRetryCount = 0, ApplicationName = "CSL-CourseDesk"
}.ConnectionString;

if (args.Contains("--bootstrap")) {
    await using var db = new SqlConnection(Connection(true)); await db.OpenAsync();
    var password = Required("Sql:Password").Replace("'", "''");
    await using var cmd = db.CreateCommand();
    cmd.CommandText = "CREATE TABLE dbo.Courses(Id int IDENTITY PRIMARY KEY, CourseName nvarchar(80) NOT NULL, Rating int NOT NULL CHECK(Rating BETWEEN 1 AND 5));"
        + $"CREATE USER csl_app WITH PASSWORD='{password}';GRANT SELECT,INSERT,UPDATE ON OBJECT::dbo.Courses TO csl_app;"
        + "INSERT INTO dbo.Courses(CourseName,Rating) VALUES(N'Azure architecture lab',4);";
    await cmd.ExecuteNonQueryAsync(); Console.WriteLine("BOOTSTRAP_PASS: table and limited application user created."); return;
}

var app = builder.Build();
app.Use(async (ctx, next) => {
    ctx.Response.Headers["X-Content-Type-Options"] = "nosniff";
    ctx.Response.Headers["Content-Security-Policy"] = "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; base-uri 'none'; form-action 'self'";
    ctx.Response.Headers["Cache-Control"] = "no-store";
    var expected = SHA256.HashData(Encoding.UTF8.GetBytes("lab:" + Required("Lab:Password")));
    bool allowed = false;
    try {
        string value = ctx.Request.Headers.Authorization.ToString();
        if (value.StartsWith("Basic ", StringComparison.Ordinal)) {
            var actual = SHA256.HashData(Convert.FromBase64String(value[6..]));
            allowed = CryptographicOperations.FixedTimeEquals(expected, actual);
        }
    } catch (FormatException) { }
    if (!allowed) { ctx.Response.StatusCode = 401; ctx.Response.Headers.WWWAuthenticate = "Basic realm=\"CourseDesk lab\", charset=\"UTF-8\""; return; }
    await next();
});

static string H(string? s) => WebUtility.HtmlEncode(s ?? "");
string Shell(string body) => "<!doctype html><html lang='en'><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'><title>CourseDesk</title>"
    + "<style>body{font:18px/1.5 system-ui;max-width:980px;margin:40px auto;padding:20px;background:#f5f8fb;color:#173447}header{border-bottom:3px solid #167fa0}section,article{background:white;padding:20px;margin:16px 0;border-radius:10px}label{display:block}input,button{font:inherit;padding:8px;margin:5px}button{background:#096d8d;color:white;border:0;border-radius:5px}small{color:#465e6d}.error{border-left:5px solid #b64524}a{color:#006d91}</style>"
    + "<header><h1>CourseDesk</h1><p>A small web application with a real Azure SQL database.</p></header>" + body
    + "<footer><small>Temporary training app • synthetic course data only • shared lab sign-in is not production identity.</small></footer></html>";

IResult DependencyFailure(HttpContext ctx, SqlException ex) {
    app.Logger.LogWarning("DB_QUERY_FAILED SqlNumber={SqlNumber} Trace={Trace}", ex.Number, ctx.TraceIdentifier);
    return Results.Content(Shell($"<section class='error'><h2>The web app is running. The database request failed.</h2><p>No database operation was confirmed successful. Check application configuration and logs.</p><p>Request reference: <code>{H(ctx.TraceIdentifier)}</code></p><a href='/'>Try again</a></section>"), "text/html", statusCode:503);
}

app.MapGet("/health/live", () => Results.Json(new { web="running", database="not checked" }));
app.MapGet("/health/db", async (HttpContext ctx) => {
    try { await using var db = new SqlConnection(Connection()); await db.OpenAsync(); await using var cmd = db.CreateCommand(); cmd.CommandText="SELECT COUNT(*) FROM dbo.Courses"; var count=await cmd.ExecuteScalarAsync(); return Results.Json(new {database="ready",courseCount=count}); }
    catch(SqlException ex) { return DependencyFailure(ctx,ex); }
});
app.MapGet("/", async (HttpContext ctx, IAntiforgery antiforgery) => {
    try {
        await using var db = new SqlConnection(Connection()); await db.OpenAsync();
        await using var cmd = db.CreateCommand(); cmd.CommandText="SELECT Id,CourseName,Rating FROM dbo.Courses ORDER BY Id";
        await using var reader = await cmd.ExecuteReaderAsync();
        var token=antiforgery.GetAndStoreTokens(ctx); var field=$"<input type='hidden' name='{H(token.FormFieldName)}' value='{H(token.RequestToken)}'>";
        var html=new StringBuilder("<section><h2>Add a course</h2><form method='post' action='/courses'>"+field+"<label>Course name <input name='name' maxlength='80' required></label><label>Rating 1–5 <input name='rating' type='number' min='1' max='5' value='3' required></label><button>Add course</button></form></section><h2>Saved courses</h2>");
        while(await reader.ReadAsync()) html.Append($"<article data-course-id='{reader.GetInt32(0)}'><form method='post' action='/courses/{reader.GetInt32(0)}'>{field}<label>Course name <input name='name' maxlength='80' required value='{H(reader.GetString(1))}'></label><label>Rating <input name='rating' type='number' min='1' max='5' required value='{reader.GetInt32(2)}'></label><button>Save changes</button></form></article>");
        return Results.Content(Shell(html.ToString()),"text/html");
    } catch(SqlException ex) { return DependencyFailure(ctx,ex); }
});
async Task<IResult> Save(HttpContext ctx, IAntiforgery antiforgery, int? id) {
    try { await antiforgery.ValidateRequestAsync(ctx); } catch(AntiforgeryValidationException) { return Results.BadRequest("Form expired or invalid; reload the page."); }
    var form=await ctx.Request.ReadFormAsync(); var name=form["name"].ToString().Trim();
    if(name.Length is <1 or >80 || !int.TryParse(form["rating"],NumberStyles.Integer,CultureInfo.InvariantCulture,out var rating) || rating is <1 or >5) return Results.BadRequest("Enter a course name and a rating from 1 to 5.");
    try {
        await using var db=new SqlConnection(Connection()); await db.OpenAsync(); await using var cmd=db.CreateCommand();
        cmd.CommandText=id.HasValue ? "UPDATE dbo.Courses SET CourseName=@name,Rating=@rating WHERE Id=@id" : "INSERT INTO dbo.Courses(CourseName,Rating) VALUES(@name,@rating)";
        cmd.Parameters.Add("@name",SqlDbType.NVarChar,80).Value=name; cmd.Parameters.Add("@rating",SqlDbType.Int).Value=rating;
        if(id.HasValue) cmd.Parameters.Add("@id",SqlDbType.Int).Value=id.Value;
        var changed=await cmd.ExecuteNonQueryAsync(); if(id.HasValue && changed!=1) return Results.NotFound();
        app.Logger.LogInformation("COURSE_SAVED Operation={Operation} Trace={Trace}",id.HasValue?"update":"insert",ctx.TraceIdentifier);
        return Results.Redirect("/");
    } catch(SqlException ex) { return DependencyFailure(ctx,ex); }
}
app.MapPost("/courses", (HttpContext ctx, IAntiforgery af) => Save(ctx,af,null));
app.MapPost("/courses/{id:int}", (HttpContext ctx, IAntiforgery af, int id) => Save(ctx,af,id));
app.Run();
