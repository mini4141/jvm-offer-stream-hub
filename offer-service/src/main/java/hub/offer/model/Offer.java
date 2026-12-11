package hub.offer.model;

import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "offer")
public class Offer {
    @Id
    private Long id;
    private String sku;
    private BigDecimal price;
    private int stock;
    private Instant updatedAt;

    protected Offer() {}

    public Offer(Long id, String sku, BigDecimal price, int stock, Instant updatedAt) {
        this.id = id;
        this.sku = sku;
        this.price = price;
        this.stock = stock;
        this.updatedAt = updatedAt;
    }

    public OfferView toView() {
        return new OfferView(id, sku, price, stock, updatedAt);
    }
}
