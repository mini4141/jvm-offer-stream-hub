package hub.order;

import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "orders")
public class Order {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;
    private Long offerId;
    private int qty;
    private BigDecimal price;
    private String status;
    private Instant createdAt;

    protected Order() {}

    public Order(Long offerId, int qty, BigDecimal price) {
        this.offerId = offerId;
        this.qty = qty;
        this.price = price;
        this.status = "CREATED";
        this.createdAt = Instant.now();
    }

    public Long getId() { return id; }
    public Long getOfferId() { return offerId; }
    public int getQty() { return qty; }
    public BigDecimal getPrice() { return price; }
    public String getStatus() { return status; }
    public Instant getCreatedAt() { return createdAt; }
}
