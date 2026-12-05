from django.db import migrations, models


class Migration(migrations.Migration):
    dependencies = [
        ("accounts", "0001_initial"),
    ]

    operations = [
        migrations.AddField(
            model_name="emailotp",
            name="purpose",
            field=models.CharField(
                choices=[("register", "Customer registration"), ("reset", "Password reset")],
                default="register",
                max_length=16,
            ),
            preserve_default=False,
        ),
    ]
