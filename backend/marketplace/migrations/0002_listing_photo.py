from django.db import migrations, models


class Migration(migrations.Migration):

    dependencies = [
        ("marketplace", "0001_initial"),
    ]

    operations = [
        migrations.AddField(
            model_name="listing",
            name="photo",
            field=models.ImageField(blank=True, upload_to="listings/"),
        ),
    ]
